///|
/// Dispatch JSON inventory input by shape. A document carrying `paths`
/// (OpenAPI 3.x) or `channels` (AsyncAPI 2.x) goes to the API spec adapter;
/// every other object is treated as the plain capability-list format.
pub fn parse_json_inventory(text : String) -> Result[Array[TopicSpec], String] {
  let root = @json.parse(text) catch {
    err => return Err("invalid JSON: " + err.to_string())
  }
  match root {
    Object(members) =>
      match members.get("paths") {
        Some(_) => parse_api_spec_inventory(text)
        None =>
          match members.get("channels") {
            Some(_) => parse_api_spec_inventory(text)
            None => parse_json_capability_list(text)
          }
      }
    _ => parse_json_capability_list(text)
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
    match TopicSpec::new(id, title) {
      Err(e) => return Err("capability " + index.to_string() + ": " + e)
      Ok(spec) => out.push(spec)
    }
  }
  Ok(out)
}
