///|
/// Fetch one remote document and parse it as JSON.
///
/// Failure modes each carry a stable `remote-*` detail tag:
///
/// - `remote-unsupported-scheme`: not an `http`/`https` URL;
/// - `remote-unreachable`: connection / transport error (DNS, refused, TLS);
/// - `remote-timeout`: the whole exchange exceeded `timeout_ms`;
/// - `remote-bad-status`: non-2xx HTTP status;
/// - `remote-oversized`: body exceeded `max_bytes`;
/// - `remote-bad-json`: body was not valid UTF-8 JSON.
///
/// Every failure is a `Result` error, never a silent skip or a raised panic.
pub async fn fetch_json(
  url : String,
  timeout_ms~ : Int32 = @audit.REMOTE_DEFAULT_TIMEOUT_MS,
  max_bytes~ : Int32 = @audit.REMOTE_DEFAULT_MAX_BYTES,
) -> Result[@json.Json, String] {
  if !@audit.is_http_ref(url) {
    return Err(@audit.REMOTE_UNSUPPORTED_SCHEME + ": " + url)
  }
  let outcome = @async.with_timeout_opt(timeout_ms, () => @http.get(url)) catch {
    e =>
      return Err(@audit.REMOTE_UNREACHABLE + ": " + url + ": " + e.to_string())
  }
  match outcome {
    None => Err(@audit.REMOTE_TIMEOUT + ": " + url)
    Some((header, body)) => {
      if header.code < 200 || header.code >= 300 {
        return Err(
          @audit.REMOTE_BAD_STATUS +
          ": " +
          url +
          " -> HTTP " +
          header.code.to_string(),
        )
      }
      let bytes = body.binary()
      if bytes.length() > max_bytes {
        return Err(
          @audit.REMOTE_OVERSIZED +
          ": " +
          url +
          " exceeds " +
          max_bytes.to_string() +
          " bytes",
        )
      }
      let text = body.text() catch {
        e =>
          return Err(@audit.REMOTE_BAD_JSON + ": " + url + ": " + e.to_string())
      }
      let value = @json.parse(text) catch {
        e =>
          return Err(@audit.REMOTE_BAD_JSON + ": " + url + ": " + e.to_string())
      }
      Ok(value)
    }
  }
}
