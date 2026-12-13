///|
/// Minimal local `$ref` resolution for JSON specs.
///
/// Supported reference forms:
///
/// - internal: `#/components/schemas/Pet`, `#/paths/~1pets`, `#/definitions/X`;
/// - relative file: `./common.json#/components/...`, `../common/schemas.json#/...`;
///   the file part is resolved against the base document key and loaded through
///   the supplied `DocLoader`;
/// - absolute remote: `http://host/common.json#/...`,
///   `https://host/common.json#/...`. The full URL is handed to the loader
///   unchanged (no relative-path join); whether the loader actually fetches it
///   depends on the injected transport. A `file:` reference is also treated as
///   an absolute key.
/// - a reference without a fragment resolves to that document root.
///
/// Array index segments follow RFC 6901: a plain nonnegative integer selects
/// that element; an out-of-bounds index is `ref-missing`; a non-numeric segment,
/// a leading-zero index such as `01`, and the append marker `-` are
/// `ref-invalid`. Resolution distinguishes three stable failure codes:
/// `ref-cycle` (reference chain revisits an already visited target),
/// `ref-missing` (target absent, or the loader cannot read the referenced
/// document), and `ref-invalid` (malformed reference or pointer). Cycles and
/// missing targets return an error instead of recursing forever or producing
/// an empty report. Remote fetch failures keep a `remote-*` detail tag inside
/// the `ref-missing` message but do not introduce a fourth stable code.
pub type DocLoader = (String) -> Result[@json.Json, String]

///|
pub enum RefError {
  Cycle(String)
  Missing(String)
  Invalid(String)
}

///|
pub const REF_CYCLE : String = "ref-cycle"

///|
pub const REF_MISSING : String = "ref-missing"

///|
pub const REF_INVALID : String = "ref-invalid"

///|
/// Detail tags carried inside a `ref-missing` message when a remote document
/// cannot be obtained. The stable failure code stays `ref-missing`; the tag
/// tells *why* the remote fetch failed without adding a fourth top-level code.
pub const REMOTE_UNREACHABLE : String = "remote-unreachable"

///|
pub const REMOTE_TIMEOUT : String = "remote-timeout"

///|
pub const REMOTE_OVERSIZED : String = "remote-oversized"

///|
pub const REMOTE_BAD_STATUS : String = "remote-bad-status"

///|
pub const REMOTE_BAD_JSON : String = "remote-bad-json"

///|
pub const REMOTE_UNSUPPORTED_SCHEME : String = "remote-unsupported-scheme"

///|
/// A public-only remote fetch rejected a loopback, private, link-local, or
/// otherwise non-public literal host before opening a connection.
pub const REMOTE_PRIVATE_ADDRESS : String = "remote-private-address"

///|
/// A redirect chain exceeded the hop limit, or revisited an already visited
/// URL (a redirect cycle).
pub const REMOTE_TOO_MANY_REDIRECTS : String = "remote-too-many-redirects"

///|
/// A caller-supplied request header was rejected: an invalid name, a CR/LF in
/// the value, an empty credential, or one of the headers the transport sets
/// itself. Refused up front instead of being silently dropped at the wire.
pub const REMOTE_BAD_HEADER : String = "remote-bad-header"

///|
/// Default whole-exchange deadline for one remote document fetch, milliseconds.
pub const REMOTE_DEFAULT_TIMEOUT_MS : Int32 = 10_000

///|
/// Default cap on one remote document body, bytes (1 MiB).
pub const REMOTE_DEFAULT_MAX_BYTES : Int32 = 1_048_576

///|
pub fn RefError::code(self : RefError) -> String {
  match self {
    Cycle(_) => REF_CYCLE
    Missing(_) => REF_MISSING
    Invalid(_) => REF_INVALID
  }
}

///|
pub fn RefError::to_string(self : RefError) -> String {
  match self {
    Cycle(target) => REF_CYCLE + ": cyclic reference " + target
    Missing(target) => REF_MISSING + ": reference target not found: " + target
    Invalid(target) => REF_INVALID + ": malformed reference: " + target
  }
}

///|
/// Dereference a JSON node against the given root document. `docs` caches
/// already loaded documents by key; `load` resolves a relative file key to a
/// parsed JSON root. Internal references resolve against `root`.
pub fn deref_node(
  root : @json.Json,
  base : String,
  docs : Array[(String, @json.Json)],
  load : DocLoader,
  node : @json.Json,
) -> Result[@json.Json, RefError] {
  deref_inner(root, base, docs, load, [], node)
}

///|
/// Result of walking a whole document and attempting to resolve every `$ref`.
pub struct RefAudit {
  total : Int32
  resolved : Int32
  failures : Array[(String, String)]
}

///|
pub fn RefAudit::total(self : RefAudit) -> Int32 {
  self.total
}

///|
pub fn RefAudit::resolved(self : RefAudit) -> Int32 {
  self.resolved
}

///|
pub fn RefAudit::failures(self : RefAudit) -> Array[(String, String)] {
  self.failures.copy()
}

///|
/// Walk `root` and attempt to resolve every literal `$ref` node in the source
/// document. Each source reference is counted once; `resolved` counts those
/// that dereferenced successfully. Resolution follows the pointer, but the
/// resolved target subtree is not re-walked, so a shared component referenced
/// from several places is not counted repeatedly. Failures keep their stable
/// error code and a human-readable detail.
pub fn audit_refs(
  root : @json.Json,
  base : String,
  load : DocLoader,
) -> RefAudit {
  let docs : Array[(String, @json.Json)] = []
  walk_node(root, base, docs, load, root)
}

///|
/// Walk `root` and collect every literal string value of a `$ref` node.
/// Each source reference appears once, in source order; non-string `$ref`
/// nodes are skipped here (they are reported as `ref-invalid` during
/// resolution). Used by the remote prefetch pass to enumerate which documents
/// must be fetched before the resolver runs.
pub fn collect_refs(root : @json.Json) -> Array[String] {
  let out : Array[String] = []
  collect_refs_into(root, out)
  out
}

///|
fn collect_refs_into(node : @json.Json, out : Array[String]) -> Unit {
  match node {
    Object(members) =>
      match members.get("$ref") {
        Some(String(value)) => out.push(value)
        Some(_) => ()
        None =>
          for (_, value) in members {
            collect_refs_into(value, out)
          }
      }
    Array(items) =>
      for value in items {
        collect_refs_into(value, out)
      }
    _ => ()
  }
}

///|
/// Scheme of a reference before its first `:`; empty when there is no scheme.
/// The scheme is lowercased. A `/` or `#` before any `:` ends the scan, so
/// relative paths and fragments are not mistaken for schemes.
pub fn scheme_of(reference : String) -> String {
  let chars = chars_of(reference)
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if c == ':' {
      return slice_chars(chars, 0, i).to_lower()
    }
    if c == '/' || c == '#' {
      break
    }
    i += 1
  }
  ""
}

///|
/// True for an `http://` or `https://` document part.
pub fn is_http_ref(doc_part : String) -> Bool {
  doc_part.has_prefix("http://") || doc_part.has_prefix("https://")
}

///|
/// True for a document part the resolver must not join against the base path:
/// an `http`/`https` URL or a `file:` absolute reference.
fn is_absolute_ref(doc_part : String) -> Bool {
  is_http_ref(doc_part) || scheme_of(doc_part) == "file"
}

///|
fn walk_node(
  root : @json.Json,
  base : String,
  docs : Array[(String, @json.Json)],
  load : DocLoader,
  node : @json.Json,
) -> RefAudit {
  match node {
    Object(members) =>
      match members.get("$ref") {
        Some(String(_)) =>
          match deref_node(root, base, docs, load, node) {
            Ok(_resolved) => { total: 1, resolved: 1, failures: [], }
            Err(e) =>
              { total: 1, resolved: 0, failures: [(e.code(), e.to_string())], }
          }
        Some(_) =>
          {
            total: 1,
            resolved: 0,
            failures: [(REF_INVALID, "\"$ref\" must be a string")],
          }
        None => {
          let mut merged : RefAudit = { total: 0, resolved: 0, failures: [], }
          for (_, value) in members {
            merged = merge_audit(
              merged,
              walk_node(root, base, docs, load, value),
            )
          }
          merged
        }
      }
    Array(items) => {
      let mut merged : RefAudit = { total: 0, resolved: 0, failures: [], }
      for value in items {
        merged = merge_audit(merged, walk_node(root, base, docs, load, value))
      }
      merged
    }
    _ => { total: 0, resolved: 0, failures: [], }
  }
}

///|
fn merge_audit(a : RefAudit, b : RefAudit) -> RefAudit {
  let failures = a.failures.copy()
  for item in b.failures {
    failures.push(item)
  }
  { total: a.total + b.total, resolved: a.resolved + b.resolved, failures, }
}

///|
fn deref_inner(
  root : @json.Json,
  base : String,
  docs : Array[(String, @json.Json)],
  load : DocLoader,
  visited : Array[String],
  node : @json.Json,
) -> Result[@json.Json, RefError] {
  match node {
    Object(members) =>
      match members.get("$ref") {
        Some(String(target_ref)) =>
          follow_ref(root, base, docs, load, visited, target_ref)
        Some(_) => Err(Invalid("\"$ref\" must be a string"))
        None => Ok(node)
      }
    _ => Ok(node)
  }
}

///|
fn follow_ref(
  root : @json.Json,
  base : String,
  docs : Array[(String, @json.Json)],
  load : DocLoader,
  visited : Array[String],
  target_ref : String,
) -> Result[@json.Json, RefError] {
  let (doc_part, fragment) = split_reference(target_ref)
  let (target_key, target_root) = match doc_part {
    "" => (base, root)
    _ if is_absolute_ref(doc_part) =>
      match find_doc(docs, doc_part) {
        Some(node) => (doc_part, node)
        None =>
          match load(doc_part) {
            Err(e) => return Err(Missing(doc_part + "#" + fragment + ": " + e))
            Ok(node) => {
              docs.push((doc_part, node))
              (doc_part, node)
            }
          }
      }
    _ => {
      let joined = join_relative(base, doc_part)
      match find_doc(docs, joined) {
        Some(node) => (joined, node)
        None =>
          match load(joined) {
            Err(e) => return Err(Missing(joined + "#" + fragment + ": " + e))
            Ok(node) => {
              docs.push((joined, node))
              (joined, node)
            }
          }
      }
    }
  }
  let cycle_key = target_key + "#" + fragment
  if contains_string(visited, cycle_key) {
    return Err(Cycle(cycle_key))
  }
  let target = match walk_pointer(target_root, fragment, cycle_key) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let next_visited = visited.copy()
  next_visited.push(cycle_key)
  deref_inner(target_root, target_key, docs, load, next_visited, target)
}

///|
fn split_reference(target_ref : String) -> (String, String) {
  let chars = chars_of(target_ref)
  let mut hash = -1
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '#' {
      hash = i
      break
    }
    i += 1
  }
  if hash < 0 {
    (target_ref.trim().to_owned(), "")
  } else {
    let doc_part = slice_chars(chars, 0, hash)
    let fragment = slice_chars(chars, hash + 1, chars.length())
    (doc_part.trim().to_owned(), fragment.trim().to_owned())
  }
}

///|
fn walk_pointer(
  root : @json.Json,
  fragment : String,
  cycle_key : String,
) -> Result[@json.Json, RefError] {
  if fragment == "" {
    return Ok(root)
  }
  if !fragment.has_prefix("/") {
    return Err(
      Invalid(cycle_key + " (JSON Pointer fragment must start with '/')"),
    )
  }
  let mut current = root
  let mut segment_index = 0
  for raw in fragment.split("/") {
    // Splitting a valid pointer always yields one leading empty segment for
    // the initial '/'. Every later empty segment is significant and selects
    // an object member whose name is the empty string (RFC 6901).
    if segment_index == 0 {
      segment_index += 1
      continue
    }
    segment_index += 1
    let token = unescape_token(raw.to_owned())
    match current {
      Object(members) =>
        match members.get(token) {
          Some(value) => current = value
          None =>
            return Err(Missing(cycle_key + " (missing key " + token + ")"))
        }
      Array(items) =>
        match parse_array_index(token, cycle_key) {
          Err(e) => return Err(e)
          Ok(index) =>
            if index < 0 || index >= items.length() {
              return Err(
                Missing(
                  cycle_key + " (array index out of bounds: " + token + ")",
                ),
              )
            } else {
              current = items[index]
            }
        }
      _ => return Err(Invalid(cycle_key + " (pointer stops at a scalar)"))
    }
  }
  Ok(current)
}

///|
/// Parse an RFC 6901 array index segment. The append marker `-`, a
/// non-numeric segment, and a leading-zero index such as `01` are malformed
/// for read resolution (`ref-invalid`); a syntactically valid index that lands
/// out of bounds is reported by the caller as `ref-missing`.
fn parse_array_index(
  token : String,
  cycle_key : String,
) -> Result[Int32, RefError] {
  if token == "-" {
    return Err(
      Invalid(cycle_key + " (array append marker '-' has no readable element)"),
    )
  }
  let chars = chars_of(token)
  if chars.is_empty() {
    return Err(Invalid(cycle_key + " (empty array index)"))
  }
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if c < '0' || c > '9' {
      return Err(
        Invalid(cycle_key + " (non-numeric array index: " + token + ")"),
      )
    }
    i += 1
  }
  if chars.length() > 1 && chars[0] == '0' {
    return Err(
      Invalid(cycle_key + " (leading-zero array index: " + token + ")"),
    )
  }
  let mut index : Int32 = 0
  for c in chars {
    let digit = c.to_int() - '0'
    if index > 214748364 || (index == 214748364 && digit > 7) {
      return Err(
        Invalid(cycle_key + " (array index overflows Int32: " + token + ")"),
      )
    }
    index = index * 10 + digit
  }
  Ok(index)
}

///|
fn unescape_token(token : String) -> String {
  let chars = chars_of(token)
  let mut out = ""
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '~' && i + 1 < chars.length() {
      if chars[i + 1] == '1' {
        out = out + "/"
        i += 2
        continue
      } else if chars[i + 1] == '0' {
        out = out + "~"
        i += 2
        continue
      }
    }
    out = out + chars[i].to_string()
    i += 1
  }
  out
}

///|
fn join_relative(base : String, relative : String) -> String {
  // `dir_segments` drops empty segments, which is right in the middle of a path
  // but loses the root of a POSIX absolute key: `/home/x/spec.json` would join to
  // `home/x/common.json` and never match a file that really is at
  // `/home/x/common.json`. A rooted base therefore keeps its leading separator. A
  // Windows drive (`E:/...`) needs nothing extra because `E:` is not empty.
  let rooted = base.length() > 0 && (base[0] == '/' || base[0] == '\\')
  let base_segments = dir_segments(base)
  // The base key names a document; drop its last segment (the file name).
  let segments : Array[String] = []
  let base_len = base_segments.length()
  let mut i = 0
  while i < base_len - 1 {
    segments.push(base_segments[i])
    i += 1
  }
  for seg in relative.split("/") {
    let token = seg.trim().to_owned()
    if token == "" || token == "." {
      continue
    } else if token == ".." {
      if !segments.is_empty() {
        let _ = segments.pop()
      }
    } else {
      segments.push(token)
    }
  }
  let joined = segments.join("/")
  if rooted {
    "/" + joined
  } else {
    joined
  }
}

///|
fn dir_segments(path : String) -> Array[String] {
  let out : Array[String] = []
  for seg in path.split("/") {
    for sub in seg.split("\\") {
      let token = sub.trim().to_owned()
      if token != "" {
        out.push(token)
      }
    }
  }
  out
}

///|
fn find_doc(docs : Array[(String, @json.Json)], wanted : String) -> @json.Json? {
  for (key, node) in docs {
    if key == wanted {
      return Some(node)
    }
  }
  None
}

///|
fn slice_chars(chars : Array[Char], start : Int32, end : Int32) -> String {
  let mut out = ""
  let mut i = start
  while i < end {
    out = out + chars[i].to_string()
    i += 1
  }
  out
}
