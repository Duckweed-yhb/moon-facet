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
/// The body is accumulated one chunk at a time: after every chunk the running
/// byte count is checked against `max_bytes`, and the connection is closed
/// as soon as the limit is exceeded. The remainder of the body is never read
/// into memory, so the accepted document stays within `max_bytes`; the only
/// extra peak is one in-flight read chunk. Every failure is a `Result` error,
/// never a silent skip or a raised panic.
pub async fn fetch_json(
  url : String,
  timeout_ms~ : Int32 = @audit.REMOTE_DEFAULT_TIMEOUT_MS,
  max_bytes~ : Int32 = @audit.REMOTE_DEFAULT_MAX_BYTES,
) -> Result[@json.Json, String] {
  if !@audit.is_http_ref(url) {
    return Err(@audit.REMOTE_UNSUPPORTED_SCHEME + ": " + url)
  }
  let outcome = @async.with_timeout_opt(timeout_ms, () => {
    fetch_streaming(url, max_bytes)
  }) catch {
    e =>
      return Err(
        @audit.REMOTE_UNREACHABLE + ": " + url + ": " + @debug.to_string(e),
      )
  }
  match outcome {
    None => Err(@audit.REMOTE_TIMEOUT + ": " + url)
    Some(result) => result
  }
}

///|
/// Open a stream, read the body incrementally under `max_bytes`, then decode
/// and parse. Runs inside the caller's timeout window; `defer` closes the
/// connection even on early return, timeout cancellation, or a raised error.
async fn fetch_streaming(
  url : String,
  max_bytes : Int32,
) -> Result[@json.Json, String] {
  let (header, conn) = @http.get_stream(url) catch {
    e =>
      return Err(
        @audit.REMOTE_UNREACHABLE + ": " + url + ": " + @debug.to_string(e),
      )
  }
  defer conn.close()
  if header.code < 200 || header.code >= 300 {
    return Err(
      @audit.REMOTE_BAD_STATUS +
      ": " +
      url +
      " -> HTTP " +
      header.code.to_string(),
    )
  }
  let acc = @buffer.Buffer()
  let mut chunk = conn.read() catch {
    e =>
      return Err(
        @audit.REMOTE_UNREACHABLE + ": " + url + ": " + @debug.to_string(e),
      )
  }
  while chunk is Some(data) {
    if acc.length() + data.length() > max_bytes {
      return Err(
        @audit.REMOTE_OVERSIZED +
        ": " +
        url +
        " exceeds " +
        max_bytes.to_string() +
        " bytes",
      )
    }
    acc.write_bytesview(data)
    chunk = conn.read() catch {
      e =>
        return Err(
          @audit.REMOTE_UNREACHABLE + ": " + url + ": " + @debug.to_string(e),
        )
    }
  }
  let text = @utf8.decode(acc.to_bytes()) catch {
    e =>
      return Err(
        @audit.REMOTE_BAD_JSON + ": " + url + ": " + @debug.to_string(e),
      )
  }
  let value = @json.parse(text) catch {
    e =>
      return Err(
        @audit.REMOTE_BAD_JSON + ": " + url + ": " + @debug.to_string(e),
      )
  }
  Ok(value)
}
