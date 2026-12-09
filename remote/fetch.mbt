///|
/// Fetch one remote document and parse it as JSON.
///
/// Failure modes each carry a stable `remote-*` detail tag:
///
/// - `remote-unsupported-scheme`: not an `http`/`https` URL, or a redirect
///   `Location` points at another scheme;
/// - `remote-unreachable`: connection / transport error (DNS, refused, TLS);
/// - `remote-timeout`: the whole exchange, including every redirect hop,
///   exceeded `timeout_ms`;
/// - `remote-bad-status`: non-2xx HTTP status;
/// - `remote-oversized`: body exceeded `max_bytes`;
/// - `remote-bad-json`: body was not valid UTF-8 JSON;
/// - `remote-too-many-redirects`: redirect chain exceeded the hop limit, or
///   revisited an already visited URL (a cycle).
///
/// Redirects are followed for `301/302/303/307/308` when a `Location` header
/// is present. Relative `Location` values are resolved against the current
/// request URL. At most `MAX_REDIRECTS` hops are followed; the same deadline
/// covers the whole chain, and every hop body is still capped by `max_bytes`.
///
/// The accepted body is accumulated one chunk at a time: after every chunk the
/// running byte count is checked against `max_bytes`, and the connection is
/// closed as soon as the limit is exceeded. The remainder of the body is never
/// read into memory, so the accepted document stays within `max_bytes`; the
/// only extra peak is one in-flight read chunk. Every failure is a `Result`
/// error, never a silent skip or a raised panic.
pub async fn fetch_json(
  url : String,
  timeout_ms~ : Int32 = @audit.REMOTE_DEFAULT_TIMEOUT_MS,
  max_bytes~ : Int32 = @audit.REMOTE_DEFAULT_MAX_BYTES,
) -> Result[@json.Json, String] {
  if !@audit.is_http_ref(url) {
    return Err(@audit.REMOTE_UNSUPPORTED_SCHEME + ": " + url)
  }
  let outcome = @async.with_timeout_opt(timeout_ms, () => {
    fetch_redirecting(url, max_bytes)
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
/// Fetch a document while rejecting obvious non-public URL targets on every
/// hop. This policy blocks localhost plus IPv4 loopback, private, link-local,
/// carrier-grade NAT, unspecified and IPv6 loopback/unspecified literals.
/// It is a fail-fast SSRF baseline, not a DNS-rebinding defence: callers that
/// accept hostile URLs must additionally resolve and pin public addresses at
/// the transport boundary.
pub async fn fetch_json_public(
  url : String,
  timeout_ms~ : Int32 = @audit.REMOTE_DEFAULT_TIMEOUT_MS,
  max_bytes~ : Int32 = @audit.REMOTE_DEFAULT_MAX_BYTES,
) -> Result[@json.Json, String] {
  match validate_public_url(url) {
    Err(e) => return Err(e)
    Ok(_) => ()
  }
  let outcome = @async.with_timeout_opt(timeout_ms, () => {
    fetch_redirecting_public(url, max_bytes)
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
/// Maximum number of redirect hops followed after the initial request.
const MAX_REDIRECTS : Int32 = 3

///|
/// Outcome of a single request hop.
priv enum HopResult {
  Redirect(String)
  Final(@json.Json)
}

///|
/// Walk the redirect chain inside one shared timeout budget. Each hop owns its
/// connection through `dispatch_hop`; the deadline is never reset between hops.
async fn fetch_redirecting(
  url0 : String,
  max_bytes : Int32,
) -> Result[@json.Json, String] {
  let mut current = url0
  let visited : Array[String] = []
  let mut redirects = 0
  while true {
    match dispatch_hop(current, max_bytes) {
      Err(e) => return Err(e)
      Ok(HopResult::Redirect(next)) => {
        if visited.contains(next) {
          return Err(
            @audit.REMOTE_TOO_MANY_REDIRECTS + ": cycle revisits " + next,
          )
        }
        if redirects >= MAX_REDIRECTS {
          return Err(
            @audit.REMOTE_TOO_MANY_REDIRECTS +
            ": " +
            current +
            " exceeds " +
            MAX_REDIRECTS.to_string() +
            " redirects",
          )
        }
        visited.push(current)
        redirects += 1
        current = next
      }
      Ok(HopResult::Final(value)) => return Ok(value)
    }
  } nobreak {
    abort("unreachable")
  }
}

///|
async fn fetch_redirecting_public(
  url0 : String,
  max_bytes : Int32,
) -> Result[@json.Json, String] {
  let mut current = url0
  let visited : Array[String] = []
  let mut redirects = 0
  while true {
    match validate_public_url(current) {
      Err(e) => return Err(e)
      Ok(_) => ()
    }
    match dispatch_hop(current, max_bytes) {
      Err(e) => return Err(e)
      Ok(HopResult::Redirect(next)) => {
        if visited.contains(next) || redirects >= MAX_REDIRECTS {
          return Err(@audit.REMOTE_TOO_MANY_REDIRECTS + ": " + next)
        }
        visited.push(current)
        redirects += 1
        current = next
      }
      Ok(HopResult::Final(value)) => return Ok(value)
    }
  } nobreak {
    abort("unreachable")
  }
}

///|
/// Validate the literal host portion of one absolute HTTP(S) URL.
pub fn validate_public_url(url : String) -> Result[Unit, String] {
  if !@audit.is_http_ref(url) {
    return Err(@audit.REMOTE_UNSUPPORTED_SCHEME + ": " + url)
  }
  let sep = match url.find("://") {
    None => return Err(@audit.REMOTE_UNREACHABLE + ": invalid URL " + url)
    Some(i) => i
  }
  let rest = url[sep + 3:]
  let end = first_authority_end(rest)
  let authority = rest[:end].to_owned()
  if authority == "" || authority.contains("@") {
    return Err(@audit.REMOTE_PRIVATE_ADDRESS + ": unsafe authority " + url)
  }
  let host = authority_host(authority).to_lower()
  if host == "localhost" ||
    host.has_suffix(".localhost") ||
    host == "::" ||
    host == "::1" {
    return Err(@audit.REMOTE_PRIVATE_ADDRESS + ": " + host)
  }
  match parse_ipv4(host) {
    None => Ok(())
    Some(o) =>
      if ipv4_is_non_public(o) {
        Err(@audit.REMOTE_PRIVATE_ADDRESS + ": " + host)
      } else {
        Ok(())
      }
  }
}

///|
fn first_authority_end(rest : StringView) -> Int32 {
  let mut i = 0
  while i < rest.length() {
    let c = rest[i]
    if c == '/' || c == '?' || c == '#' {
      return i
    }
    i += 1
  }
  rest.length()
}

///|
fn authority_host(authority : String) -> String {
  if authority.has_prefix("[") {
    match authority.find("]") {
      Some(i) => authority[1:i].to_owned()
      None => authority
    }
  } else {
    match authority.find(":") {
      Some(i) => authority[:i].to_owned()
      None => authority
    }
  }
}

///|
fn parse_ipv4(host : String) -> Array[Int32]? {
  let out : Array[Int32] = []
  for part in host.split(".") {
    let chars : Array[Char] = []
    for c in part {
      chars.push(c)
    }
    if chars.is_empty() {
      return None
    }
    let mut value = 0
    for c in chars {
      if c < '0' || c > '9' {
        return None
      }
      value = value * 10 + c.to_int() - '0'
      if value > 255 {
        return None
      }
    }
    out.push(value)
  }
  if out.length() == 4 {
    Some(out)
  } else {
    None
  }
}

///|
fn ipv4_is_non_public(o : Array[Int32]) -> Bool {
  o[0] == 0 ||
  o[0] == 10 ||
  o[0] == 127 ||
  (o[0] == 100 && o[1] >= 64 && o[1] <= 127) ||
  (o[0] == 169 && o[1] == 254) ||
  (o[0] == 172 && o[1] >= 16 && o[1] <= 31) ||
  (o[0] == 192 && o[1] == 168) ||
  o[0] >= 224
}

///|
/// Open one stream, either resolve its redirect target or read the final body
/// incrementally under `max_bytes`. `defer` closes the connection even on
/// early return, timeout cancellation, or a raised error.
async fn dispatch_hop(
  url : String,
  max_bytes : Int32,
) -> Result[HopResult, String] {
  let (header, conn) = @http.get_stream(url) catch {
    e =>
      return Err(
        @audit.REMOTE_UNREACHABLE + ": " + url + ": " + @debug.to_string(e),
      )
  }
  defer conn.close()
  if is_redirect_status(header.code) {
    let location = match header.headers.get("Location") {
      Some(v) => v
      None =>
        return Err(
          @audit.REMOTE_BAD_STATUS +
          ": " +
          url +
          " -> HTTP " +
          header.code.to_string() +
          " without Location",
        )
    }
    match resolve_redirect(url, location) {
      Ok(next) => return Ok(HopResult::Redirect(next))
      Err(e) => return Err(e)
    }
  }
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
  Ok(HopResult::Final(value))
}

///|
/// True for the HTTP status codes that carry a `Location` redirect.
fn is_redirect_status(code : Int32) -> Bool {
  code == 301 || code == 302 || code == 303 || code == 307 || code == 308
}

///|
/// Resolve a `Location` value against the current request URL into an absolute
/// `http`/`https` URL. Other schemes are rejected as unsupported.
fn resolve_redirect(base : String, location : String) -> Result[String, String] {
  let location = strip_fragment(location)
  // Absolute HTTP(S) URL.
  if location.has_prefix("http://") || location.has_prefix("https://") {
    return Ok(location)
  }
  // Protocol-relative: `//host/path` inherits the base scheme.
  if location.has_prefix("//") {
    let scheme = base_scheme(base)
    if scheme == "http" || scheme == "https" {
      return Ok(scheme + ":" + location)
    }
    return Err(@audit.REMOTE_UNSUPPORTED_SCHEME + ": " + location)
  }
  // Any other absolute scheme (ftp://, mailto:, ...) is unsupported.
  if location.find("://") is Some(_) {
    return Err(@audit.REMOTE_UNSUPPORTED_SCHEME + ": " + location)
  }
  let base_nofrag = strip_fragment(base)
  let sep = match base_nofrag.find("://") {
    Some(i) => i
    None => return Err(@audit.REMOTE_UNREACHABLE + ": invalid base url " + base)
  }
  let scheme = base_nofrag[:sep].to_lower()
  let rest = base_nofrag[sep + 3:]
  let slash = match rest.find("/") {
    Some(i) => i
    None => rest.length()
  }
  let host = rest[:slash].to_owned()
  let base_path = if slash < rest.length() {
    rest[slash:].to_owned()
  } else {
    "/"
  }
  let joined = if location.has_prefix("/") {
    host + location
  } else {
    dir_of(base_path) + location
  }
  Ok((scheme + "://" + normalize_path(joined)).to_owned())
}

///|
/// Scheme of an absolute URL, lowercased; empty when no `://` separator.
fn base_scheme(url : String) -> String {
  match url.find("://") {
    Some(i) => url[:i].to_lower().to_owned()
    None => ""
  }
}

///|
/// Drop the fragment (`#...`) from a URL; fragments never select a document.
fn strip_fragment(url : String) -> String {
  match url.find("#") {
    Some(i) => url[:i].to_owned()
    None => url
  }
}

///|
/// Split a path into path part and query (`?...`), keeping the query prefix.
fn split_query(s : String) -> (String, String) {
  match s.find("?") {
    Some(i) => (s[:i].to_owned(), s[i:].to_owned())
    None => (s, "")
  }
}

///|
/// Directory portion of a request path, with a trailing slash.
fn dir_of(path : String) -> String {
  let (p, query) = split_query(path)
  let segs : Array[String] = []
  for seg in p.split("/") {
    segs.push(seg.to_owned())
  }
  if !segs.is_empty() {
    let _ = segs.pop()
  }
  segs.join("/") + "/" + query
}

///|
/// Normalize `.` and `..` segments of an absolute path; preserve the query.
fn normalize_path(p : String) -> String {
  let (path, query) = split_query(p)
  let segs : Array[String] = []
  for seg in path.split("/") {
    let token = seg.to_owned()
    if token == "" || token == "." {
      continue
    } else if token == ".." {
      if !segs.is_empty() {
        let _ = segs.pop()
      }
    } else {
      segs.push(token)
    }
  }
  "/" + segs.join("/") + query
}
