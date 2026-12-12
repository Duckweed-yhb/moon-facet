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
///   revisited an already visited URL (a cycle);
/// - `remote-private-address`: the URL literal, or the address a hostname
///   resolved to, is outside the public-address policy;
/// - `remote-bad-header`: a caller-supplied request header was invalid, empty,
///   or one the transport sets itself.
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
///
/// `redirects` selects the redirect policy explicitly; the default follows
/// up to `MAX_REDIRECTS` hops. `headers` are validated request headers (see
/// `bearer_headers` / `cookie_headers`), sent to the origin of the first URL and
/// dropped on a cross-origin redirect. This entry point applies **no** address
/// policy: it is the plain fetcher for trusted URLs.
pub async fn fetch_json(
  url : String,
  timeout_ms~ : Int32 = @audit.REMOTE_DEFAULT_TIMEOUT_MS,
  max_bytes~ : Int32 = @audit.REMOTE_DEFAULT_MAX_BYTES,
  redirects~ : RedirectPolicy = Follow,
  headers~ : Array[(String, String)] = [],
) -> Result[@json.Json, String] {
  match fetch_text(url, timeout_ms~, max_bytes~, redirects~, headers~) {
    Err(e) => Err(e)
    Ok(text) => parse_body(url, text)
  }
}

///|
/// Body-text form of `fetch_json`: the plain fetcher for trusted URLs, with no
/// address policy. It exists so Markdown and TSV documents reuse the same
/// transport instead of taking a JSON round trip.
pub async fn fetch_text(
  url : String,
  timeout_ms~ : Int32 = @audit.REMOTE_DEFAULT_TIMEOUT_MS,
  max_bytes~ : Int32 = @audit.REMOTE_DEFAULT_MAX_BYTES,
  redirects~ : RedirectPolicy = Follow,
  headers~ : Array[(String, String)] = [],
) -> Result[String, String] {
  let map = match validate_headers(headers) {
    Err(e) => return Err(e)
    Ok(v) => v
  }
  run_fetch(url, timeout_ms, max_bytes, false, redirects, plain_opener(), map)
}

///|
/// Fetch a document while rejecting obvious non-public URL targets on every
/// hop. This policy blocks localhost plus IPv4 loopback, private, link-local,
/// carrier-grade NAT, benchmark, documentation, unspecified and IPv6
/// loopback/unspecified literals.
///
/// It inspects URL **text** only, so it is a fail-fast SSRF baseline and not a
/// DNS-rebinding defence: a hostname that resolves to a private address still
/// passes. Use `fetch_json_pinned` when the URL may be hostile.
pub async fn fetch_json_public(
  url : String,
  timeout_ms~ : Int32 = @audit.REMOTE_DEFAULT_TIMEOUT_MS,
  max_bytes~ : Int32 = @audit.REMOTE_DEFAULT_MAX_BYTES,
  redirects~ : RedirectPolicy = Follow,
  headers~ : Array[(String, String)] = [],
) -> Result[@json.Json, String] {
  let map = match validate_headers(headers) {
    Err(e) => return Err(e)
    Ok(v) => v
  }
  match
    run_fetch(url, timeout_ms, max_bytes, true, redirects, plain_opener(), map) {
    Err(e) => Err(e)
    Ok(text) => parse_body(url, text)
  }
}

///|
/// Fetch a document from a hostile URL: literal policy on every hop **plus**
/// resolve-once address pinning through `pinned_tunnel`.
///
/// The resolver answer is checked against the public-address policy and the
/// connection is opened to that same answer, so a name that flips from a
/// public address to a private one between validation and connect (DNS
/// rebinding) cannot reach an internal service. A rejected answer surfaces as
/// `remote-private-address`, not as a generic transport failure.
///
/// TLS still validates the certificate against the hostname in the URL; the
/// pinned literal is only the transport destination.
///
/// Native and wasm only. The js backend hands the whole exchange to the host
/// runtime, which owns DNS and the socket, so there is no place to pin an
/// address; the entry point is absent there rather than silently degraded.
#cfg(any(target="native", target="wasm"))
pub async fn fetch_json_pinned(
  url : String,
  timeout_ms~ : Int32 = @audit.REMOTE_DEFAULT_TIMEOUT_MS,
  max_bytes~ : Int32 = @audit.REMOTE_DEFAULT_MAX_BYTES,
  redirects~ : RedirectPolicy = Follow,
  headers~ : Array[(String, String)] = [],
) -> Result[@json.Json, String] {
  match fetch_text_pinned(url, timeout_ms~, max_bytes~, redirects~, headers~) {
    Err(e) => Err(e)
    Ok(text) => parse_body(url, text)
  }
}

///|
/// Body-text form of `fetch_json_pinned`, for callers that need the raw
/// document (Markdown, TSV, JSON) rather than a parsed JSON value.
#cfg(any(target="native", target="wasm"))
pub async fn fetch_text_pinned(
  url : String,
  timeout_ms~ : Int32 = @audit.REMOTE_DEFAULT_TIMEOUT_MS,
  max_bytes~ : Int32 = @audit.REMOTE_DEFAULT_MAX_BYTES,
  redirects~ : RedirectPolicy = Follow,
  headers~ : Array[(String, String)] = [],
) -> Result[String, String] {
  fetch_text_with_dialer(
    url,
    dialer=pinned_tunnel,
    timeout_ms~,
    max_bytes~,
    redirects~,
    public_only=true,
    headers~,
  )
}

///|
/// Fetch the body text through a caller-supplied connection factory.
///
/// `dialer` receives the hostname and port of each hop and must return a
/// passthrough connection to the transport destination. It is the seam where
/// a host injects its own address policy — `pinned_tunnel` is the shipped one.
/// `public_only` additionally applies the literal URL policy on every hop.
pub async fn fetch_text_with_dialer(
  url : String,
  dialer~ : async (StringView, UInt16) -> @http.ClientConnection,
  timeout_ms~ : Int32 = @audit.REMOTE_DEFAULT_TIMEOUT_MS,
  max_bytes~ : Int32 = @audit.REMOTE_DEFAULT_MAX_BYTES,
  redirects~ : RedirectPolicy = Follow,
  public_only~ : Bool = false,
  headers~ : Array[(String, String)] = [],
) -> Result[String, String] {
  let map = match validate_headers(headers) {
    Err(e) => return Err(e)
    Ok(v) => v
  }
  run_fetch(
    url,
    timeout_ms,
    max_bytes,
    public_only,
    redirects,
    dialer_opener(dialer),
    map,
  )
}

///|
/// Explicit redirect policy. `NoFollow` turns any `3xx` into
/// `remote-bad-status` without reading `Location`, so a caller can refuse to
/// be walked to a second origin.
#derive(Eq, @debug.Debug)
pub(all) enum RedirectPolicy {
  Follow
  NoFollow
}

///|
/// Maximum number of redirect hops followed after the initial request.
const MAX_REDIRECTS : Int32 = 3

///|
/// Outcome of a single request hop.
priv enum HopResult {
  Redirect(String)
  Final(String)
}

///|
/// Connection strategy for one hop. Everything the caller cares about — the
/// timeout budget, the byte cap, redirect handling and the `remote-*` mapping —
/// lives in `run_fetch`, so the default, pinned, proxied and custom-trust
/// transports differ only in how a socket is opened.
type HopOpener = async (String, @http.Headers) -> (
  @http.ResponseHeader,
  @http.ClientConnection,
)

///|
/// The default transport: one `@http.get_stream` per hop.
fn plain_opener() -> HopOpener {
  async fn(
    url : String,
    headers : @http.Headers,
  ) -> (@http.ResponseHeader, @http.ClientConnection) {
    @http.get_stream(url, headers~)
  }
}

///|
/// The dialer seam: the caller supplies the connection factory, `pinned_tunnel`
/// is the shipped one. Address policy inside the dialer runs where the socket is
/// opened, which is the only place it can be enforced.
fn dialer_opener(
  dialer : async (StringView, UInt16) -> @http.ClientConnection,
) -> HopOpener {
  let proxy = @http.Proxy::custom_tunnel(dialer)
  async fn(
    url : String,
    headers : @http.Headers,
  ) -> (@http.ResponseHeader, @http.ClientConnection) {
    @http.get_stream(url, headers~, proxy~)
  }
}

///|
/// Shared front door: scheme check, optional literal policy, one timeout budget
/// for the whole chain, and a single mapping from raised errors to `remote-*`.
async fn run_fetch(
  url : String,
  timeout_ms : Int32,
  max_bytes : Int32,
  public_only : Bool,
  policy : RedirectPolicy,
  opener : HopOpener,
  headers : @http.Headers,
) -> Result[String, String] {
  if !@audit.is_http_ref(url) {
    return Err(@audit.REMOTE_UNSUPPORTED_SCHEME + ": " + url)
  }
  if public_only {
    match validate_public_url(url) {
      Err(e) => return Err(e)
      Ok(_) => ()
    }
  }
  let outcome = @async.with_timeout_opt(timeout_ms, () => {
    fetch_chain(url, max_bytes, public_only, policy, opener, headers)
  }) catch {
    PrivateAddressError(msg) =>
      return Err(@audit.REMOTE_PRIVATE_ADDRESS + ": " + msg)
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
/// Parse an accepted body as JSON, tagging failure `remote-bad-json`.
fn parse_body(url : String, text : String) -> Result[@json.Json, String] {
  Ok(@json.parse(text)) catch {
    e => Err(@audit.REMOTE_BAD_JSON + ": " + url + ": " + @debug.to_string(e))
  }
}

///|
/// Walk the redirect chain inside one shared timeout budget. Each hop owns its
/// connection through `dispatch_hop`; the deadline is never reset between hops.
async fn fetch_chain(
  url0 : String,
  max_bytes : Int32,
  public_only : Bool,
  policy : RedirectPolicy,
  opener : HopOpener,
  headers : @http.Headers,
) -> Result[String, String] {
  let mut current = url0
  let visited : Array[String] = []
  let mut redirects = 0
  while true {
    if public_only {
      match validate_public_url(current) {
        Err(e) => return Err(e)
        Ok(_) => ()
      }
    }
    // A credential belongs to the origin it was written for: a redirect that
    // leaves that origin drops the headers instead of forwarding them.
    let hop_headers = if same_origin(url0, current) {
      headers
    } else {
      let empty : @http.Headers = Map([])
      empty
    }
    match dispatch_hop(current, max_bytes, policy, opener, hop_headers) {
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
      Ok(HopResult::Final(text)) => return Ok(text)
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
  // 192.0.2.0/24, 198.51.100.0/24, 203.0.113.0/24 documentation ranges.
  (o[0] == 192 && o[1] == 0 && o[2] == 2) ||
  (o[0] == 198 && o[1] == 51 && o[2] == 100) ||
  (o[0] == 203 && o[1] == 0 && o[2] == 113) ||
  // 198.18.0.0/15 benchmarking.
  (o[0] == 198 && (o[1] == 18 || o[1] == 19)) ||
  o[0] >= 224
}

///|
/// Open one stream, either resolve its redirect target or read the final body
/// incrementally under `max_bytes`. `defer` closes the connection even on
/// early return, timeout cancellation, or a raised error.
///
/// `opener` opens the connection for one hop, so every hop — including each
/// redirect target — goes through the same transport, and through the same
/// address policy whenever that opener pins an address. `headers` are the
/// caller's validated headers for this hop; `fetch_chain` clears them before a
/// cross-origin hop reaches here.
async fn dispatch_hop(
  url : String,
  max_bytes : Int32,
  policy : RedirectPolicy,
  opener : HopOpener,
  headers : @http.Headers,
) -> Result[HopResult, String] {
  let (header, conn) = opener(url, headers) catch {
    PrivateAddressError(msg) =>
      return Err(@audit.REMOTE_PRIVATE_ADDRESS + ": " + msg)
    e =>
      return Err(
        @audit.REMOTE_UNREACHABLE + ": " + url + ": " + @debug.to_string(e),
      )
  }
  defer conn.close()
  if is_redirect_status(header.code) {
    if policy is NoFollow {
      return Err(
        @audit.REMOTE_BAD_STATUS +
        ": " +
        url +
        " -> HTTP " +
        header.code.to_string() +
        " (redirects disabled)",
      )
    }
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
  Ok(HopResult::Final(text))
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
