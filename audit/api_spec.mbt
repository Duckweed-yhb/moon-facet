///|
/// Adapter for OpenAPI 3.x and AsyncAPI 2.x JSON specifications. Each HTTP
/// operation (or channel operation) becomes one `TopicSpec` handed to the same
/// comparison core used by the Markdown, TSV, and JSON list adapters.
///
/// Stable topic id rule, applied deterministically to every operation:
///
/// ```text
/// <verb>-<path-normalized>
/// ```
///
/// - verb is lowercased: `get`/`post`/`put`/`delete`/`patch`/`head`/
///   `options`/`trace` for OpenAPI, `subscribe`/`publish` for AsyncAPI;
/// - leading and trailing slashes are stripped, remaining segments are joined
///   with `-`;
/// - a path parameter segment such as `{user_id}` becomes `param-user-id`;
/// - every segment is lowercased, so `GET /Users/{Id}` and
///   `get /users/{id}` map to the same topic id.
///
/// The title is the operation `summary`, falling back to `operationId`, then
/// to `verb path`. The adapter resolves local `$ref` nodes (internal
/// `#/...` pointers and relative file references supplied through a loader)
/// before reading `operationId` or `summary`; a cyclic or missing reference
/// fails closed with a stable `ref-cycle`/`ref-missing`/`ref-invalid` error
/// instead of being treated as an empty operation. The adapter does not pull
/// in a third-party spec parser.
pub fn parse_api_spec_inventory(
  text : String,
) -> Result[Array[TopicSpec], String] {
  let root = @json.parse(text) catch {
    err => return Err("invalid JSON: " + err.to_string())
  }
  parse_api_spec_root(root, "spec.json")
}

///|
/// How deep the specification is turned into capabilities.
///
/// `Operations` is one capability per HTTP operation, the historical view.
/// `Schema` keeps every operation and adds one capability per parameter, per
/// top-level request-body field and per response (plus its top-level fields), so
/// a contract-level removal shows up as a missing capability id like
/// `post-backups.param.retention_days`.
///
/// The id never encodes a type, a required flag or a default: those appear in
/// the title only, because a type change is not a capability disappearing. That
/// keeps the "rewrite is not a gap" rule that the whole tool rests on, and
/// leaves type equivalence deliberately out of scope.
pub(all) enum SpecDepth {
  Operations
  Schema
}

///|
/// Root-level entry shared by the JSON and YAML adapters. A YAML document is
/// read into `@json.Json` first and then reaches this same function, so the
/// YAML reader adds no second normalization path: identity rules, `$ref`
/// resolution and error codes stay here.
pub fn parse_api_spec_root(
  root : @json.Json,
  base : String,
) -> Result[Array[TopicSpec], String] {
  let docs : Array[(String, @json.Json)] = []
  let load = fn(key : String) -> Result[@json.Json, String] {
    Err(
      "external file reference \"" +
      key +
      "\" is not supported by the single-file adapter",
    )
  }
  parse_root(root, base, docs, load, Operations)
}

///|
/// Root-level entry with an explicit loader and depth. The CLI uses it to load a
/// directory of specifications so relative `$ref` files resolve instead of
/// failing closed, and to ask for the per-parameter / per-field capability view.
pub fn parse_api_spec_levels(
  root : @json.Json,
  base : String,
  load : DocLoader,
  depth~ : SpecDepth = Operations,
) -> Result[Array[TopicSpec], String] {
  let docs : Array[(String, @json.Json)] = []
  parse_root(root, base, docs, load, depth)
}

///|
/// Adapter entry that also accepts a document loader for relative file
/// references. `base` names the current document (used to resolve `./` and
/// `../` parts); the loader returns a parsed JSON root for a joined key.
pub fn parse_api_spec_inventory_with_loader(
  text : String,
  base : String,
  load : DocLoader,
) -> Result[Array[TopicSpec], String] {
  let root = @json.parse(text) catch {
    err => return Err("invalid JSON: " + err.to_string())
  }
  parse_root(root, base, [], load, Operations)
}

///|
fn parse_root(
  root : @json.Json,
  base : String,
  docs : Array[(String, @json.Json)],
  load : DocLoader,
  depth : SpecDepth,
) -> Result[Array[TopicSpec], String] {
  let members = match root {
    Object(members) => members
    _ => return Err("spec root must be a JSON object")
  }
  let container_key = match members.get("paths") {
    Some(Object(_)) => "paths"
    Some(_) => return Err("\"paths\" must be an object")
    None =>
      match members.get("channels") {
        Some(Object(_)) => "channels"
        Some(_) => return Err("\"channels\" must be an object")
        None =>
          return Err(
            "missing \"paths\" (OpenAPI 3.x) or \"channels\" (AsyncAPI 2.x)",
          )
      }
  }
  let container = match members.get(container_key) {
    Some(Object(members)) => members
    _ => return Err("\"" + container_key + "\" must be an object")
  }
  let entries : Array[(String, String, String, TopicSpec)] = []
  let seen_operation_ids : Array[String] = []
  for (address, node) in container {
    let item = match deref_node(root, base, docs, load, node) {
      Err(e) =>
        return Err(container_key + " \"" + address + "\": " + e.to_string())
      Ok(value) => value
    }
    let node_members = match item {
      Object(members) => members
      _ =>
        return Err(container_key + " \"" + address + "\" must be a JSON object")
    }
    for (verb_raw, op) in node_members {
      let verb = verb_raw.to_lower()
      if !is_known_verb(verb) {
        if is_structural_key(verb) {
          // A path item / channel item may carry the structural keys its own
          // specification allows (`description`, path-level `parameters`, ...).
          // They are not operations, so they produce no capability; anything
          // else still fails closed instead of being ignored silently.
          continue
        }
        return Err(
          "unsupported verb \"" + verb_raw + "\" at \"" + address + "\"",
        )
      }
      let op_node = match deref_node(root, base, docs, load, op) {
        Err(e) =>
          return Err(
            verb.to_string() + " \"" + address + "\": " + e.to_string(),
          )
        Ok(value) => value
      }
      let op_members = match op_node {
        Object(members) => members
        _ =>
          return Err(
            verb.to_string() + " \"" + address + "\" must be a JSON object",
          )
      }
      let operation_id = match read_optional_string(op_members, "operationId") {
        Err(e) => return Err(verb.to_string() + " \"" + address + "\": " + e)
        Ok(value) => value
      }
      if operation_id is Some(oid) && oid != "" {
        if contains_string(seen_operation_ids, oid) {
          return Err("duplicate operationId: " + oid)
        }
        seen_operation_ids.push(oid)
      }
      let summary = match read_optional_string(op_members, "summary") {
        Err(e) => return Err(verb.to_string() + " \"" + address + "\": " + e)
        Ok(value) => value
      }
      let topic_id = match normalize_topic_id(verb, address) {
        Err(e) => return Err("\"" + address + "\": " + e)
        Ok(value) => value
      }
      let title = match summary {
        Some(label) if label != "" => label
        _ =>
          match operation_id {
            Some(oid) if oid != "" => oid
            _ => verb.to_string() + " " + address
          }
      }
      let spec = match TopicSpec::new(topic_id, title) {
        Err(e) => return Err(verb.to_string() + " \"" + address + "\": " + e)
        Ok(value) => value
      }
      entries.push((address, verb, topic_id, spec))
      if depth is Schema {
        match
          append_schema_entries(
            entries, address, verb, topic_id, title, root, base, docs, load, op_members,
          ) {
          Err(e) => return Err(verb.to_string() + " \"" + address + "\": " + e)
          Ok(_) => ()
        }
      }
    }
  }
  Ok(sort_api_entries(entries))
}

///|
fn is_known_verb(verb : String) -> Bool {
  match verb {
    "get"
    | "post"
    | "put"
    | "delete"
    | "patch"
    | "head"
    | "options"
    | "trace"
    | "subscribe"
    | "publish" => true
    _ => false
  }
}

///|
fn read_optional_string(
  members : Map[String, @json.Json],
  key : String,
) -> Result[String?, String] {
  match members.get(key) {
    Some(String(value)) => Ok(Some(value.trim().to_owned()))
    Some(_) => Err("\"" + key + "\" must be a string")
    None => Ok(None)
  }
}

///|
fn normalize_topic_id(verb : String, path : String) -> Result[String, String] {
  let raw = path.trim()
  if raw == "" {
    return Err("empty path")
  }
  let segments : Array[String] = []
  for segment in raw.split("/") {
    let trimmed = segment.trim().to_owned()
    if trimmed == "" {
      continue
    }
    match normalize_segment(trimmed) {
      Err(e) => return Err(e)
      Ok(value) => segments.push(value)
    }
  }
  if segments.is_empty() {
    // The root path "/" has no named segments; map it to a stable `root`
    // segment instead of failing closed.
    Ok(verb.to_lower() + "-root")
  } else {
    Ok(verb.to_lower() + "-" + segments.join("-"))
  }
}

///|
/// A segment that is exactly `{name}` keeps the historical `param-<name>` rule.
/// Every other segment is lowercased and each character outside `[a-z0-9._-]`
/// (including `%` itself) is percent-encoded as `%hh` with lowercase hex, so
/// `@me` -> `%40me`, `responses?beta=true` -> `responses%3fbeta%3dtrue` and an
/// in-segment `{streetlightId}` -> `%7bstreetlightid%7d`. The mapping is
/// reversible and leaves every previously accepted id unchanged.
fn normalize_segment(segment : String) -> Result[String, String] {
  let chars : Array[Char] = []
  for c in segment {
    chars.push(c)
  }
  if chars.is_empty() {
    return Err("empty path segment")
  }
  if chars[0] == '{' && chars[chars.length() - 1] == '}' {
    let inner : Array[Char] = []
    for i in 1..<(chars.length() - 1) {
      inner.push(chars[i])
    }
    if inner.is_empty() {
      return Err("empty parameter name in segment: " + segment)
    }
    for c in inner {
      if !is_id_char(c) {
        return Err("invalid parameter name in segment: " + segment)
      }
    }
    let mut name = ""
    for c in inner {
      name = name + (if c == '_' { "-" } else { c.to_string() })
    }
    return Ok("param-" + name.to_lower())
  }
  let hex = [
    "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f",
  ]
  let mut out = ""
  for c in segment.to_lower() {
    let plain = (c >= 'a' && c <= 'z') ||
      (c >= '0' && c <= '9') ||
      c == '-' ||
      c == '.' ||
      c == '_'
    if plain {
      out = out + c.to_string()
    } else {
      for b in @utf8.encode(c.to_string()) {
        let n = b.to_int()
        out = out + "%" + hex[n / 16] + hex[n % 16]
      }
    }
  }
  Ok(out)
}

///|
fn sort_api_entries(
  entries : Array[(String, String, String, TopicSpec)],
) -> Array[TopicSpec] {
  let mut remaining = entries.copy()
  let out : Array[TopicSpec] = []
  while remaining.length() > 0 {
    let mut best = 0
    let mut i = 1
    while i < remaining.length() {
      if api_entry_less(remaining[i], remaining[best]) {
        best = i
      }
      i += 1
    }
    out.push(remaining[best].3)
    let next : Array[(String, String, String, TopicSpec)] = []
    for j in 0..<remaining.length() {
      if j != best {
        next.push(remaining[j])
      }
    }
    remaining = next
  }
  out
}

///|
fn api_entry_less(
  a : (String, String, String, TopicSpec),
  b : (String, String, String, TopicSpec),
) -> Bool {
  if a.0 != b.0 {
    return str_less(a.0, b.0)
  }
  if a.1 != b.1 {
    return str_less(a.1, b.1)
  }
  str_less(a.2, b.2)
}

///|
/// Append the per-parameter, per-request-body-field and per-response
/// capabilities of one operation.
///
/// One level below the operation only: a parameter name, a top-level request
/// body property, a response status and that response's top-level properties.
/// Going deeper would turn the tool into a schema differ, and the point here is
/// still "which declared capabilities does the target still have". A repeated id
/// (the same field name under two media types) is emitted once.
///
/// Every id keeps the operation id as its prefix, so a report reads as
/// `post-backups.param.retention_days`, not as a JSON pointer.
fn append_schema_entries(
  entries : Array[(String, String, String, TopicSpec)],
  address : String,
  verb : String,
  topic_id : String,
  title : String,
  root : @json.Json,
  base : String,
  docs : Array[(String, @json.Json)],
  load : DocLoader,
  op_members : Map[String, @json.Json],
) -> Result[Unit, String] {
  let emitted : Array[String] = []
  match op_members.get("parameters") {
    None => ()
    Some(node) => {
      let resolved = match deref_node(root, base, docs, load, node) {
        Err(e) => return Err("parameters: " + e.to_string())
        Ok(value) => value
      }
      match resolved {
        Array(items) =>
          for item in items {
            let parameter = match deref_node(root, base, docs, load, item) {
              Err(e) => return Err("parameters: " + e.to_string())
              Ok(value) => value
            }
            let members = match parameter {
              Object(members) => members
              _ => return Err("parameters: a parameter must be a JSON object")
            }
            let name = match read_optional_string(members, "name") {
              Err(e) => return Err("parameters: " + e)
              Ok(Some(value)) if value != "" => value
              _ => return Err("parameters: a parameter has no \"name\"")
            }
            let location = match read_optional_string(members, "in") {
              Err(e) => return Err("parameters: " + e)
              Ok(Some(value)) => value
              Ok(None) => "unknown"
            }
            let kind = match parameter_type(root, base, docs, load, members) {
              Err(e) => return Err("parameters: " + e)
              Ok(value) => value
            }
            let suffix = match field_suffix(name) {
              Err(e) => return Err("parameters: " + e)
              Ok(value) => value
            }
            push_schema_entry(
              entries,
              emitted,
              address,
              verb,
              topic_id + ".param." + suffix,
              title + ": " + location + " parameter " + name + kind,
            )
          }
        _ => return Err("parameters: must be an array of parameters")
      }
    }
  }
  // Request body: the top-level properties of the first media type that has a
  // schema with named properties. Media types are interchangeable for a
  // capability inventory, and emitting every media type again would only
  // duplicate the same field names.
  match op_members.get("requestBody") {
    None => ()
    Some(node) => {
      let body = match deref_node(root, base, docs, load, node) {
        Err(e) => return Err("requestBody: " + e.to_string())
        Ok(value) => value
      }
      let members = match body {
        Object(members) => members
        _ => return Err("requestBody: must be a JSON object")
      }
      let fields = match schema_properties(root, base, docs, load, members) {
        Err(e) => return Err("requestBody: " + e)
        Ok(value) => value
      }
      for field in fields {
        let (name, kind) = field
        let suffix = match field_suffix(name) {
          Err(e) => return Err("requestBody: " + e)
          Ok(value) => value
        }
        push_schema_entry(
          entries,
          emitted,
          address,
          verb,
          topic_id + ".body." + suffix,
          title + ": request body field " + name + kind,
        )
      }
    }
  }
  match op_members.get("responses") {
    None => ()
    Some(node) => {
      let responses = match deref_node(root, base, docs, load, node) {
        Err(e) => return Err("responses: " + e.to_string())
        Ok(value) => value
      }
      let members = match responses {
        Object(members) => members
        _ => return Err("responses: must be a JSON object")
      }
      for (status, response_node) in members {
        let suffix = match field_suffix(status) {
          Err(e) => return Err("responses: " + e)
          Ok(value) => value
        }
        push_schema_entry(
          entries,
          emitted,
          address,
          verb,
          topic_id + ".response." + suffix,
          title + ": response " + status,
        )
        let response = match deref_node(root, base, docs, load, response_node) {
          Err(e) =>
            return Err("responses: \"" + status + "\": " + e.to_string())
          Ok(value) => value
        }
        let response_members = match response {
          Object(members) => members
          _ => return Err("responses: \"" + status + "\" must be a JSON object")
        }
        let fields = match
          schema_properties(root, base, docs, load, response_members) {
          Err(e) => return Err("responses: \"" + status + "\": " + e)
          Ok(value) => value
        }
        for field in fields {
          let (name, kind) = field
          let field_id = match field_suffix(name) {
            Err(e) => return Err("responses: \"" + status + "\": " + e)
            Ok(value) => value
          }
          push_schema_entry(
            entries,
            emitted,
            address,
            verb,
            topic_id + ".response." + suffix + "." + field_id,
            title + ": response " + status + " field " + name + kind,
          )
        }
      }
    }
  }
  Ok(())
}

///|
fn push_schema_entry(
  entries : Array[(String, String, String, TopicSpec)],
  emitted : Array[String],
  address : String,
  verb : String,
  topic_id : String,
  title : String,
) -> Unit {
  if contains_string(emitted, topic_id) {
    return
  }
  let spec = match TopicSpec::new(topic_id, title) {
    Err(_) => return
    Ok(value) => value
  }
  emitted.push(topic_id)
  entries.push((address, verb, topic_id, spec))
}

///|
/// Top-level property names of a schema, with the declared type when it has one.
/// Returns an empty list when there is no schema or no named property, which is
/// not an error: a body or response may legitimately be untyped.
fn schema_properties(
  root : @json.Json,
  base : String,
  docs : Array[(String, @json.Json)],
  load : DocLoader,
  members : Map[String, @json.Json],
) -> Result[Array[(String, String)], String] {
  let schema = match schema_of(root, base, docs, load, members) {
    Err(e) => return Err(e)
    Ok(Some(value)) => value
    Ok(None) => return Ok([])
  }
  let schema_members = match schema {
    Object(members) => members
    _ => return Ok([])
  }
  let out : Array[(String, String)] = []
  match schema_members.get("properties") {
    Some(Object(properties)) =>
      for (name, node) in properties {
        let kind = match type_of_node(root, base, docs, load, node) {
          Err(e) => return Err("property \"" + name + "\": " + e)
          Ok(value) => value
        }
        out.push((name, kind))
      }
    Some(_) => return Err("\"properties\" must be an object")
    None => ()
  }
  Ok(out)
}

///|
/// The schema node of an object that may carry it directly (`schema`) or behind
/// a `content` map (request body, response). The first media type is used.
fn schema_of(
  root : @json.Json,
  base : String,
  docs : Array[(String, @json.Json)],
  load : DocLoader,
  members : Map[String, @json.Json],
) -> Result[@json.Json?, String] {
  match members.get("schema") {
    Some(node) => {
      let resolved = match deref_node(root, base, docs, load, node) {
        Err(e) => return Err("schema: " + e.to_string())
        Ok(value) => value
      }
      return Ok(Some(resolved))
    }
    None => ()
  }
  match members.get("content") {
    Some(node) => {
      let content = match deref_node(root, base, docs, load, node) {
        Err(e) => return Err("content: " + e.to_string())
        Ok(value) => value
      }
      match content {
        Object(media_types) =>
          for (_, media) in media_types {
            let media_resolved = match
              deref_node(root, base, docs, load, media) {
              Err(e) => return Err("content: " + e.to_string())
              Ok(value) => value
            }
            match media_resolved {
              Object(media_members) =>
                match media_members.get("schema") {
                  Some(schema_node) => {
                    let resolved = match
                      deref_node(root, base, docs, load, schema_node) {
                      Err(e) => return Err("content: " + e.to_string())
                      Ok(value) => value
                    }
                    return Ok(Some(resolved))
                  }
                  None => ()
                }
              _ => ()
            }
          }
        _ => return Err("\"content\" must be an object")
      }
    }
    None => ()
  }
  Ok(None)
}

///|
fn parameter_type(
  root : @json.Json,
  base : String,
  docs : Array[(String, @json.Json)],
  load : DocLoader,
  members : Map[String, @json.Json],
) -> Result[String, String] {
  match members.get("schema") {
    Some(node) => {
      let resolved = match deref_node(root, base, docs, load, node) {
        Err(e) => return Err("schema: " + e.to_string())
        Ok(value) => value
      }
      type_of_node(root, base, docs, load, resolved)
    }
    None => Ok("")
  }
}

///|
fn type_of_node(
  root : @json.Json,
  base : String,
  docs : Array[(String, @json.Json)],
  load : DocLoader,
  node : @json.Json,
) -> Result[String, String] {
  let resolved = match deref_node(root, base, docs, load, node) {
    Err(e) => return Err(e.to_string())
    Ok(value) => value
  }
  match resolved {
    Object(members) =>
      match members.get("type") {
        Some(String(kind)) => Ok(" (" + kind + ")")
        _ => Ok("")
      }
    _ => Ok("")
  }
}

///|
/// A capability id component for a parameter name, a field name or a status
/// code: lowercased, and every character the id charset rejects becomes `-`.
fn field_suffix(name : String) -> Result[String, String] {
  let trimmed = name.trim()
  if trimmed.is_empty() {
    return Err("empty name")
  }
  let lower = trimmed.to_lower()
  let mut out = ""
  for c in lower {
    if is_id_char(c) {
      out = out + c.to_string()
    } else {
      out = out + "-"
    }
  }
  Ok(out)
}

///|
/// Structural keys a path item (OpenAPI 3.x) or channel item (AsyncAPI 2.x) may
/// carry next to its operations. They are skipped rather than treated as an
/// unknown verb, so a real-world document with a path-level `description` or a
/// shared `parameters` block is readable; any other key still fails closed.
fn is_structural_key(key : String) -> Bool {
  match key {
    "description"
    | "summary"
    | "parameters"
    | "servers"
    | "bindings"
    | "deprecated"
    | "$ref" => true
    _ => false
  }
}
