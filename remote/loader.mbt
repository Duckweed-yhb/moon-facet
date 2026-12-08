///|
/// Build the resolver loader for a mixed local/remote audit.
///
/// - `http`/`https` keys are served from `prefetched`; a remote URL absent
///   from the prefetch map falls back to its recorded `remote-*` failure, or to
///   `remote-unreachable` if it was never attempted. It is never silently
///   treated as an empty document.
/// - every other key (internal base, relative file, `file:`) delegates to
///   `local_loader`.
pub fn make_loader(
  prefetched : Array[(String, @json.Json)],
  failures : Array[(String, String)],
  local_loader : @audit.DocLoader,
) -> @audit.DocLoader {
  fn(key : String) -> Result[@json.Json, String] {
    if @audit.is_http_ref(key) {
      match find_doc(prefetched, key) {
        Some(node) => Ok(node)
        None =>
          match find_failure(failures, key) {
            Some(message) => Err(message)
            None =>
              Err(
                @audit.REMOTE_UNREACHABLE + ": " + key + " was not prefetched",
              )
          }
      }
    } else {
      local_loader(key)
    }
  }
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
fn find_failure(failures : Array[(String, String)], wanted : String) -> String? {
  for (key, message) in failures {
    if key == wanted {
      return Some(message)
    }
  }
  None
}
