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
  parse_root(root, base, docs, load)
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
  parse_root(root, base, [], load)
}

///|
fn parse_root(
  root : @json.Json,
  base : String,
  docs : Array[(String, @json.Json)],
  load : DocLoader,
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
  let entries : Array[(String, String, TopicSpec)] = []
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
      entries.push((address, verb, spec))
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
fn normalize_segment(segment : String) -> Result[String, String] {
  let chars : Array[Char] = []
  for c in segment {
    chars.push(c)
  }
  if chars.is_empty() {
    return Err("empty path segment")
  }
  if chars[0] == '{' {
    if chars[chars.length() - 1] != '}' {
      return Err("unbalanced brace in path segment: " + segment)
    }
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
    Ok("param-" + name.to_lower())
  } else {
    for c in chars {
      if c == '{' || c == '}' {
        return Err("unbalanced brace in path segment: " + segment)
      }
    }
    let lower = segment.to_lower()
    for c in lower {
      if !is_id_char(c) {
        return Err("invalid character in path segment: " + segment)
      }
    }
    Ok(lower)
  }
}

///|
fn sort_api_entries(
  entries : Array[(String, String, TopicSpec)],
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
    out.push(remaining[best].2)
    let next : Array[(String, String, TopicSpec)] = []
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
  a : (String, String, TopicSpec),
  b : (String, String, TopicSpec),
) -> Bool {
  if a.0 != b.0 {
    return str_less(a.0, b.0)
  }
  str_less(a.1, b.1)
}
