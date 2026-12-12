///|
/// Request headers for remote document fetches, written the way a caller
/// writes them down:
///
/// ```moonbit nocheck
/// let headers = @remote.bearer_headers(token) // [("Authorization", "Bearer <token>")]
///
/// let headers = @remote.cookie_headers("session", value) // [("Cookie", "session=<value>")]
/// ```
///
/// Header names must be HTTP tokens and values must not contain CR/LF, so a
/// credential cannot smuggle in a second header or a request line. The five
/// headers the transport sets itself (`Host`, `User-Agent`, `Accept-Encoding`,
/// `Content-Length`, `Transfer-Encoding`) are refused instead of being accepted
/// and then silently dropped, which would hide a misconfiguration.
///
/// Every failure carries the `remote-bad-header` tag.
pub fn validate_headers(
  headers : Array[(String, String)],
) -> Result[@http.Headers, String] {
  let map : @http.Headers = Map([])
  for entry in headers {
    let (name, value) = entry
    let trimmed_name = name.trim().to_owned()
    let trimmed_value = value.trim().to_owned()
    match header_problem(trimmed_name, trimmed_value) {
      Some(reason) => return Err(@audit.REMOTE_BAD_HEADER + ": " + reason)
      None => ()
    }
    map.set(@http.CaseInsensitiveString(trimmed_name), trimmed_value)
  }
  Ok(map)
}

///|
/// `Authorization: Bearer <token>` for a token endpoint that expects a bearer
/// credential. The token must be non-empty and free of whitespace: a header
/// value with spaces is almost always a truncated copy-paste, not intent.
pub fn bearer_headers(
  token : String,
) -> Result[Array[(String, String)], String] {
  let trimmed = token.trim().to_owned()
  if trimmed == "" {
    return Err(@audit.REMOTE_BAD_HEADER + ": empty bearer token")
  }
  if trimmed.contains(" ") ||
    trimmed.contains("\t") ||
    trimmed.contains("\r") ||
    trimmed.contains("\n") {
    return Err(
      @audit.REMOTE_BAD_HEADER + ": bearer token must not contain whitespace",
    )
  }
  Ok([("Authorization", "Bearer " + trimmed)])
}

///|
/// One `Cookie: <name>=<value>` header. The value may not contain `;` (which
/// would append a second cookie) or CR/LF (which would end the header block).
pub fn cookie_headers(
  name : String,
  value : String,
) -> Result[Array[(String, String)], String] {
  let cookie_name = name.trim().to_owned()
  let cookie_value = value.trim().to_owned()
  if cookie_name == "" {
    return Err(@audit.REMOTE_BAD_HEADER + ": empty cookie name")
  }
  if cookie_value == "" {
    return Err(@audit.REMOTE_BAD_HEADER + ": empty cookie value")
  }
  if cookie_value.contains(";") ||
    cookie_value.contains("\r") ||
    cookie_value.contains("\n") {
    return Err(
      @audit.REMOTE_BAD_HEADER +
      ": cookie value must not contain \";\" or CR/LF",
    )
  }
  match header_problem(cookie_name, cookie_name + "=" + cookie_value) {
    Some(reason) => Err(@audit.REMOTE_BAD_HEADER + ": " + reason)
    None => Ok([("Cookie", cookie_name + "=" + cookie_value)])
  }
}

///|
fn header_problem(name : String, value : String) -> String? {
  if name == "" {
    return Some("empty header name")
  }
  for c in name {
    if !header_name_char(c) {
      return Some("invalid header name: " + name)
    }
  }
  if transport_owned_header(name) {
    return Some("header " + name + " is set by the transport")
  }
  if value == "" {
    return Some("empty value for header " + name)
  }
  if value.contains("\r") || value.contains("\n") {
    return Some("header " + name + " value contains CR/LF")
  }
  None
}

///|
/// RFC 7230 token characters, the only ones allowed in a header name.
fn header_name_char(c : Char) -> Bool {
  if c.is_ascii_alphabetic() || c.is_ascii_digit() {
    return true
  }
  match c {
    '!'
    | '#'
    | '$'
    | '%'
    | '&'
    | '\''
    | '*'
    | '+'
    | '-'
    | '.'
    | '^'
    | '_'
    | '`'
    | '|'
    | '~' => true
    _ => false
  }
}

///|
/// Headers the HTTP transport writes itself; setting them here would be
/// dropped on the floor, so they are refused up front.
fn transport_owned_header(name : String) -> Bool {
  let lower = name.to_lower()
  lower == "host" ||
  lower == "user-agent" ||
  lower == "accept-encoding" ||
  lower == "content-length" ||
  lower == "transfer-encoding"
}
