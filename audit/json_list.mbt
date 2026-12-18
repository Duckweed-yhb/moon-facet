///|
/// Dispatch JSON inventory input by shape. A document carrying `paths`
/// (OpenAPI 3.x) or `channels` (AsyncAPI 2.x) goes to the API spec adapter;
/// every other object is treated as the plain capability-list format.
pub fn parse_json_inventory(text : String) -> Result[Array[TopicSpec], String] {
  parse_json_inventory_with(
    text,
    "spec.json",
    no_external_files(),
    depth=Operations,
  )
}

///|
/// Dispatch a parsed JSON document with an explicit loader and depth. The CLI
/// uses this so a specification directory can resolve its relative `$ref` files
/// and so the per-parameter capability view is one flag away, without a second
/// adapter.
pub fn parse_json_inventory_with(
  text : String,
  base : String,
  load : DocLoader,
  depth~ : SpecDepth = Operations,
) -> Result[Array[TopicSpec], String] {
  let root = @json.parse(text) catch {
    err => return Err("invalid JSON: " + err.to_string())
  }
  dispatch_inventory_root(root, base, load, depth)
}

///|
/// The loader used when a caller supplies no file directory: any relative
/// reference fails closed instead of being silently treated as absent.
pub fn no_external_files() -> DocLoader {
  fn(key : String) -> Result[@json.Json, String] {
    Err(
      "external file reference \"" +
      key +
      "\" is not supported by the single-file adapter; pass a reference directory",
    )
  }
}

///|
/// Shape dispatch shared by the JSON and YAML adapters: a document carrying
/// `paths` (OpenAPI 3.x) or `channels` (AsyncAPI 2.x) is a specification,
/// everything else is a plain capability list. Both input formats therefore
/// land on the same adapters, the same identity rules and the same error codes;
/// adding YAML added a reader and nothing else.
fn dispatch_inventory_root(
  root : @json.Json,
  base : String,
  load : DocLoader,
  depth : SpecDepth,
) -> Result[Array[TopicSpec], String] {
  match root {
    Object(members) =>
      if members.get("paths") is Some(_) || members.get("channels") is Some(_) {
        parse_api_spec_levels(root, base, load, depth~)
      } else {
        capability_list_root(root)
      }
    _ => capability_list_root(root)
  }
}

///|
/// Parse a JSON capability inventory. The expected shape is:
///
/// ```json
/// {
///   "capabilities": [
///     { "id": "auth", "title": "Authentication" },
///     { "id": "backup", "title": "Backup and restore" }
///   ]
/// }
/// ```
///
/// This adapter is a thin format bridge over the same `TopicSpec` model used
/// by the Markdown and TSV adapters. It adds no identity rules: titles are
/// labels only, and stable matching still happens through the explicit id.
pub fn parse_json_capability_list(
  text : String,
) -> Result[Array[TopicSpec], String] {
  let root = @json.parse(text) catch {
    err => return Err("invalid JSON: " + err.to_string())
  }
  capability_list_root(root)
}

///|
fn capability_list_root(root : @json.Json) -> Result[Array[TopicSpec], String] {
  let members = match root {
    Object(members) => members
    _ => return Err("capability list root must be a JSON object")
  }
  let capabilities = match members.get("capabilities") {
    Some(Array(arr)) => arr
    Some(_) => return Err("\"capabilities\" must be an array")
    None => return Err("missing \"capabilities\" array")
  }
  let out : Array[TopicSpec] = []
  for index, item in capabilities {
    let entry = match item {
      Object(entry) => entry
      _ =>
        return Err("capability " + index.to_string() + " must be a JSON object")
    }
    let id = match entry.get("id") {
      Some(String(s)) => s.trim().to_owned()
      Some(_) =>
        return Err(
          "capability " + index.to_string() + ": \"id\" must be a string",
        )
      None => return Err("capability " + index.to_string() + ": missing \"id\"")
    }
    let title = match entry.get("title") {
      Some(String(s)) => s.trim().to_owned()
      Some(_) =>
        return Err(
          "capability " + index.to_string() + ": \"title\" must be a string",
        )
      None =>
        return Err("capability " + index.to_string() + ": missing \"title\"")
    }
    let since = match entry.get("since") {
      Some(String(s)) => s.trim().to_owned()
      Some(_) =>
        return Err(
          "capability " + index.to_string() + ": \"since\" must be a string",
        )
      None => ""
    }
    let changed = match entry.get("changed") {
      Some(String(s)) => s.trim().to_owned()
      Some(_) =>
        return Err(
          "capability " + index.to_string() + ": \"changed\" must be a string",
        )
      None => ""
    }
    let deprecated = match entry.get("deprecated") {
      Some(String(s)) => s.trim().to_owned()
      Some(_) =>
        return Err(
          "capability " +
          index.to_string() +
          ": \"deprecated\" must be a string",
        )
      None => ""
    }
    match TopicSpec::new(id, title, since~, changed~, deprecated~) {
      Err(e) => return Err("capability " + index.to_string() + ": " + e)
      Ok(spec) => out.push(spec)
    }
  }
  Ok(out)
}
