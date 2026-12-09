///|
/// Raised when a hostname resolves to an address the public policy rejects.
/// The fetch layer maps it to `remote-private-address` so a rebinding attempt
/// is distinguishable from an ordinary transport failure.
///
/// The type exists on every target so the fetch layer can always classify it;
/// only the native/wasm dialer below ever raises it, hence the js build sees
/// the constructor as unused.
#derive(@debug.Debug)
#warnings("-unused_constructor")
pub suberror PrivateAddressError {
  PrivateAddressError(String)
}

///|
/// Public-address policy applied to a **resolved** address, not to URL text.
///
/// `validate_public_url` only inspects literals, so a hostname that resolves
/// to `127.0.0.1` passes it. This predicate is the second half of the policy:
/// it is checked on the answer returned by the resolver, immediately before
/// the connection is opened to that same answer.
///
/// Rejected: IPv4 unspecified / loopback / private / link-local / CGNAT /
/// benchmark / documentation ranges / multicast and reserved; IPv6
/// unspecified, loopback, link-local, unique-local, multicast, any address
/// carrying a zone index, and IPv4-mapped or IPv4-compatible forms whose
/// embedded IPv4 address is itself non-public.
#cfg(any(target="native", target="wasm"))
pub fn ip_is_public(ip : @socket.IpAddr) -> Bool {
  match ip {
    Ipv4(word) => ipv4_word_is_public(word)
    Ipv6(bytes, scope_id~) => ipv6_bytes_are_public(bytes, scope_id)
  }
}

///|
/// Reuse the octet policy of `validate_public_url` on a resolved IPv4 word.
/// The word carries the first octet in its most significant byte.
#cfg(any(target="native", target="wasm"))
fn ipv4_word_is_public(word : UInt32) -> Bool {
  let octets : Array[Int32] = [
    (word >> 24).reinterpret_as_int(),
    ((word >> 16) & 255).reinterpret_as_int(),
    ((word >> 8) & 255).reinterpret_as_int(),
    (word & 255).reinterpret_as_int(),
  ]
  !ipv4_is_non_public(octets)
}

///|
#cfg(any(target="native", target="wasm"))
fn ipv6_bytes_are_public(bytes : Bytes, scope_id : UInt32) -> Bool {
  if bytes.length() != 16 || scope_id != 0 {
    return false
  }
  // `::` unspecified, and `::1` loopback.
  let mut leading_zero = 0
  while leading_zero < 16 && bytes[leading_zero] == 0 {
    leading_zero += 1
  }
  if leading_zero == 16 {
    return false
  }
  if leading_zero == 15 && bytes[15] == 1 {
    return false
  }
  // `::ffff:a.b.c.d` (IPv4-mapped) and `::a.b.c.d` (IPv4-compatible) carry an
  // IPv4 destination; judge them by the embedded address, never by the prefix.
  if leading_zero >= 10 {
    let mapped = bytes[10] == 255 && bytes[11] == 255
    let compatible = leading_zero >= 12
    if mapped || compatible {
      let embedded : Array[Int32] = [
        bytes[12].to_int(),
        bytes[13].to_int(),
        bytes[14].to_int(),
        bytes[15].to_int(),
      ]
      return !ipv4_is_non_public(embedded)
    }
  }
  // `fe80::/10` link-local.
  if bytes[0] == 0xFE && (bytes[1] & 0xC0) == 0x80 {
    return false
  }
  // `fc00::/7` unique-local.
  if (bytes[0] & 0xFE) == 0xFC {
    return false
  }
  // `ff00::/8` multicast.
  if bytes[0] == 0xFF {
    return false
  }
  true
}

///|
/// Resolve `host` **once**, reject a non-public answer, and open a passthrough
/// tunnel to that exact address.
///
/// This closes the DNS-rebinding window: the address that was validated is the
/// address that is connected to, because the connection is opened to the
/// resolved IP literal and no second lookup happens. `@socket.Addr::resolve`
/// returns one address, so there is no "validate the first, connect to another"
/// gap either.
///
/// The returned connection is a plain-HTTP passthrough pipe to the pinned IP.
/// When the caller requested `https`, `@http` layers TLS on top of this pipe
/// with the **original hostname**, so SNI and certificate hostname validation
/// still refer to the name in the URL, not to the pinned literal.
///
/// Raises `PrivateAddressError` when the answer is non-public; resolver and
/// transport failures propagate unchanged.
///
/// Reachability note: pinning one address gives up the Happy-Eyeballs fallback
/// that `Tcp::connect_to_host` performs, so a dead first answer becomes a
/// timeout instead of a silent retry. Retrying is deliberately not done here —
/// the point is that the connected address is the validated one. The resolver
/// is asked to prefer IPv4 (`FavorV4`, which still falls back to IPv6 when a
/// name has no A record) because dual-stack names commonly publish unreachable
/// AAAA answers; measured on this host, 2 of the 4 AAAA addresses of
/// `raw.githubusercontent.com` timed out while all 4 A addresses connected.
#cfg(any(target="native", target="wasm"))
pub async fn pinned_tunnel(
  host : StringView,
  port : UInt16,
) -> @http.ClientConnection {
  let addr = @socket.Addr::resolve(host, port~, protocol=FavorV4)
  guard ip_is_public(addr.ip) else {
    raise PrivateAddressError("\{host} resolved to \{addr.ip}")
  }
  // `IpAddr::to_string` already brackets IPv6 literals.
  let conn = @http.ClientConnection("http://\{addr.ip}:\{port}")
  errdefer conn.close()
  conn.enter_passthrough_mode()
  conn
}
