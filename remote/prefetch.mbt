///|
/// Result of one remote prefetch pass. `docs` holds every document fetched
/// during the pass, keyed by its absolute document URL (fragment stripped).
/// `failures` pairs each URL that could not be fetched with its `remote-*`
/// detail tag. A single unreachable document does not abort the pass; the
/// resolver records such references as `ref-missing` with the detail tag.
pub struct PrefetchResult {
  docs : Array[(String, @json.Json)]
  failures : Array[(String, String)]
}

///|
pub fn PrefetchResult::docs(
  self : PrefetchResult,
) -> Array[(String, @json.Json)] {
  self.docs.copy()
}

///|
pub fn PrefetchResult::failures(
  self : PrefetchResult,
) -> Array[(String, String)] {
  self.failures.copy()
}

///|
/// Scan `root` and recursively every fetched remote document for literal
/// `http(s)` `$ref` URLs. Each URL is fetched at most once per pass, so the
/// same remote document referenced from several places downloads once.
/// Non-remote references (internal `#/...`, relative files) are left to the
/// local loader and are not touched here.
pub async fn prefetch_remote(
  root : @json.Json,
  timeout_ms~ : Int32 = @audit.REMOTE_DEFAULT_TIMEOUT_MS,
  max_bytes~ : Int32 = @audit.REMOTE_DEFAULT_MAX_BYTES,
  headers~ : Array[(String, String)] = [],
) -> PrefetchResult {
  let docs : Array[(String, @json.Json)] = []
  let failures : Array[(String, String)] = []
  let visited : Array[String] = []
  let queue : Array[String] = []
  queue_http_refs(@audit.collect_refs(root), visited, queue)
  let mut i = 0
  while i < queue.length() {
    let url = queue[i]
    i += 1
    match fetch_json(url, timeout_ms~, max_bytes~, headers~) {
      Err(e) => failures.push((url, e))
      Ok(doc) => {
        docs.push((url, doc))
        queue_http_refs(@audit.collect_refs(doc), visited, queue)
      }
    }
  }
  { docs, failures, }
}

///|
fn queue_http_refs(
  refs : Array[String],
  visited : Array[String],
  queue : Array[String],
) -> Unit {
  for reference in refs {
    let doc_part = document_part(reference)
    if @audit.is_http_ref(doc_part) && !contains_str(visited, doc_part) {
      visited.push(doc_part)
      queue.push(doc_part)
    }
  }
}

///|
/// Strip the fragment after the first `#`; the document part is what the
/// resolver hands to the loader.
fn document_part(reference : String) -> String {
  let chars : Array[Char] = []
  for c in reference {
    chars.push(c)
  }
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
    reference
  } else {
    let mut out = ""
    for j in 0..<hash {
      out = out + chars[j].to_string()
    }
    out
  }
}

///|
fn contains_str(items : Array[String], want : String) -> Bool {
  for item in items {
    if item == want {
      return true
    }
  }
  false
}
