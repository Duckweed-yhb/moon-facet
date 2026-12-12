///|
/// Transport entry points that need a socket or a trust store, available on
/// native and wasm only.
///
/// The js backend hands the whole exchange to the host runtime: it owns DNS,
/// the socket and the trust store, and `@http.Proxy::Proxy` does not exist
/// there. Rather than accept a proxy or a custom root and quietly ignore it,
/// these entry points are not exported on js at all — a compile error is a
/// better answer than a security parameter that does nothing.
///
/// What each parameter does, and does not do:
///
/// - `headers`: request headers on every hop, validated by `validate_headers`.
///   They are sent **only to the origin of the first URL**; a redirect that
///   crosses origins drops them instead of forwarding the credential.
/// - `proxy`: an HTTP proxy URL for a plain `CONNECT` tunnel. With a proxy the
///   address actually dialed is the proxy's decision, so the literal URL policy
///   is the only address check left: resolve-once pinning and a proxy cannot be
///   combined, because pinning happens where the socket is opened.
/// - `trust`: a trusted root for TLS (`@tls.TrustedRoot`), for an endpoint
///   whose CA is not in the system store. Certificate hostname and validity are
///   still checked; this replaces the root, not the verification.
/// - `public_only`: the literal URL policy (localhost, private/loopback
///   literals, userinfo in the authority) checked on every hop. On by default;
///   turning it off is only for a caller that supplies its own address policy
///   and already knows the URL is trusted.
#cfg(any(target="native", target="wasm"))
pub async fn fetch_text_with_transport(
  url : String,
  headers~ : Array[(String, String)] = [],
  proxy~ : String? = None,
  trust~ : @tls.TrustedRoot? = None,
  public_only~ : Bool = true,
  timeout_ms~ : Int32 = @audit.REMOTE_DEFAULT_TIMEOUT_MS,
  max_bytes~ : Int32 = @audit.REMOTE_DEFAULT_MAX_BYTES,
  redirects~ : RedirectPolicy = Follow,
) -> Result[String, String] {
  let map = match validate_headers(headers) {
    Err(e) => return Err(e)
    Ok(v) => v
  }
  let opener = transport_opener(proxy, trust)
  run_fetch(url, timeout_ms, max_bytes, public_only, redirects, opener, map)
}

///|
/// JSON form of `fetch_text_with_transport`.
#cfg(any(target="native", target="wasm"))
pub async fn fetch_json_with_transport(
  url : String,
  headers~ : Array[(String, String)] = [],
  proxy~ : String? = None,
  trust~ : @tls.TrustedRoot? = None,
  public_only~ : Bool = true,
  timeout_ms~ : Int32 = @audit.REMOTE_DEFAULT_TIMEOUT_MS,
  max_bytes~ : Int32 = @audit.REMOTE_DEFAULT_MAX_BYTES,
  redirects~ : RedirectPolicy = Follow,
) -> Result[@json.Json, String] {
  let text = match
    fetch_text_with_transport(
      url,
      headers~,
      proxy~,
      trust~,
      public_only~,
      timeout_ms~,
      max_bytes~,
      redirects~,
    ) {
    Err(e) => return Err(e)
    Ok(v) => v
  }
  parse_body(url, text)
}

///|
/// Fetch through an HTTP proxy (`CONNECT` tunnel). Same address policy, timeout,
/// byte cap and redirect handling as every other entry point; the difference is
/// only where the socket is opened.
#cfg(any(target="native", target="wasm"))
pub async fn fetch_json_via_proxy(
  url : String,
  proxy~ : String,
  headers~ : Array[(String, String)] = [],
  public_only~ : Bool = true,
  timeout_ms~ : Int32 = @audit.REMOTE_DEFAULT_TIMEOUT_MS,
  max_bytes~ : Int32 = @audit.REMOTE_DEFAULT_MAX_BYTES,
  redirects~ : RedirectPolicy = Follow,
) -> Result[@json.Json, String] {
  fetch_json_with_transport(
    url,
    headers~,
    proxy=Some(proxy),
    public_only~,
    timeout_ms~,
    max_bytes~,
    redirects~,
  )
}

///|
/// Fetch with an explicit trusted root instead of the system store. Meant for an
/// endpoint signed by a CA the system does not know; the certificate is still
/// validated against the hostname in the URL.
#cfg(any(target="native", target="wasm"))
pub async fn fetch_json_trusted(
  url : String,
  trust~ : @tls.TrustedRoot,
  headers~ : Array[(String, String)] = [],
  public_only~ : Bool = true,
  timeout_ms~ : Int32 = @audit.REMOTE_DEFAULT_TIMEOUT_MS,
  max_bytes~ : Int32 = @audit.REMOTE_DEFAULT_MAX_BYTES,
  redirects~ : RedirectPolicy = Follow,
) -> Result[@json.Json, String] {
  fetch_json_with_transport(
    url,
    headers~,
    trust=Some(trust),
    public_only~,
    timeout_ms~,
    max_bytes~,
    redirects~,
  )
}

///|
/// Pick the connection strategy for the requested transport.
#cfg(any(target="native", target="wasm"))
fn transport_opener(proxy : String?, trust : @tls.TrustedRoot?) -> HopOpener {
  match (proxy, trust) {
    (None, None) => plain_opener()
    (Some(proxy_url), None) => proxy_opener(proxy_url)
    // A custom root can only be passed through the `ClientConnection`
    // constructor, which is also the one place a proxy can ride along, so a
    // trust store switches to that path.
    (proxy_url, Some(root)) => client_opener(proxy_url, root)
  }
}

///|
#cfg(any(target="native", target="wasm"))
fn proxy_opener(proxy_url : String) -> HopOpener {
  async fn(
    url : String,
    headers : @http.Headers,
  ) -> (@http.ResponseHeader, @http.ClientConnection) {
    @http.get_stream(url, headers~, proxy=@http.Proxy::Proxy(proxy_url))
  }
}

///|
/// Open each hop with `@http.ClientConnection`, the only constructor that takes
/// a trusted root. Origin and request target are split here because that
/// constructor takes `scheme://host[:port]` plus a separate target; everything
/// after the socket is opened (status handling, redirects, the byte cap, the
/// timeout, the error tags) is the same code path as every other opener.
#cfg(any(target="native", target="wasm"))
fn client_opener(proxy_url : String?, trust : @tls.TrustedRoot) -> HopOpener {
  async fn(
    url : String,
    headers : @http.Headers,
  ) -> (@http.ResponseHeader, @http.ClientConnection) {
    let (origin, target) = split_origin(url)
    let proxy : @http.Proxy? = match proxy_url {
      None => None
      Some(value) => Some(@http.Proxy::Proxy(value))
    }
    let conn = @http.ClientConnection(origin, headers~, proxy?, trust~)
    errdefer conn.close()
    conn.request(@http.RequestMethod::Get, target)
    let header = conn.end_request()
    (header, conn)
  }
}

///|
/// Split an absolute URL into the origin a connection is opened to and the
/// request target sent on the wire. A fragment never reaches the server; an
/// empty path becomes `/`, and a bare query keeps its leading `?`.
pub fn split_origin(url : String) -> (String, String) {
  let sep = match url.find("://") {
    Some(i) => i
    None => return (url, "/")
  }
  let rest = url[sep + 3:]
  let mut end = rest.length()
  let mut i = 0
  while i < rest.length() {
    let c = rest[i]
    if c == '/' || c == '?' || c == '#' {
      end = i
      break
    }
    i += 1
  }
  let origin = url[:sep + 3].to_owned() + rest[:end].to_owned()
  let tail = rest[end:].to_owned()
  let tail = match tail.find("#") {
    Some(k) => tail[:k].to_owned()
    None => tail
  }
  let target = if tail == "" {
    "/"
  } else if tail.has_prefix("/") {
    tail
  } else {
    "/" + tail
  }
  (origin, target)
}

///|
/// True when two absolute URLs share scheme + authority. Decides whether the
/// caller's credentials may travel on a redirect hop.
pub fn same_origin(left : String, right : String) -> Bool {
  origin_key(left) == origin_key(right)
}

///|
fn origin_key(url : String) -> String {
  let (origin, _) = split_origin(url)
  origin.to_lower()
}
