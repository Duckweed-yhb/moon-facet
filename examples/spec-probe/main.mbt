///|
/// Reusable probe for large specification runs (native / wasm / wasm-gc, never CI).
///
/// Two modes, because host file IO does not exist on every backend:
///
/// - `spec-probe <spec.json> [schema]` reads a document from disk. That needs
///   `moonbitlang/core/async/fs`, and `fs/moon.pkg` gates its whole implementation
///   (`file.mbt`, `dir.mbt`, `utils.mbt`, ... listed as `[ "native", "wasm" ]`) and
///   its own imports to native / wasm, so this mode cannot exist on wasm-gc.
/// - `spec-probe --synthetic <chars> [schema]` builds a specification of that size
///   **in memory** and runs it through the same parse + `$ref` walk + adapter
///   pipeline, needing no host IO. wasm-gc becomes measurable that way: what is
///   measured is the audit core on a document of that size, not the remote file.
///
/// Both modes print one JSON line: bytes, topics, refs, refsResolved,
/// refFailures, ms. `"synthetic":true` marks the generated document.
///
/// Run: `moon run examples/spec-probe --target native -- path/to/spec.json`
///
/// `main` must be async for the file mode (host IO); the synthetic mode does no
/// async work, so on wasm-gc that annotation has nothing to await. The suppression
/// is the same one core uses for its target-gated async entry points.
#warnings("-unused_async")
async fn main {
  let args : Array[String] = @env.args()[1:].to_owned()
  let depth = if args.contains("schema") {
    @audit.SpecDepth::Schema
  } else {
    @audit.SpecDepth::Operations
  }
  let synthetic_bytes = match synthetic_size(args) {
    Some(size) => size
    None => 0
  }
  let base = if synthetic_bytes > 0 {
    "synthetic://spec.json"
  } else {
    match args {
      [path, ..] => path
      _ => {
        println(
          "usage: spec-probe <spec.json> [schema] | spec-probe --synthetic <chars> [schema]",
        )
        @env.exit(2)
        return
      }
    }
  }
  let text = if synthetic_bytes > 0 {
    generate_spec(synthetic_bytes)
  } else {
    match read_spec(base) {
      Ok(value) => value
      Err(message) => {
        println("read-error: " + message)
        @env.exit(2)
        return
      }
    }
  }
  let bytes = text.length()
  let start = @async.now()
  let root = @json.parse(text) catch {
    e => {
      println("json-error: " + e.to_string())
      @env.exit(2)
      return
    }
  }
  let refs = @audit.audit_refs(root, base, @audit.no_external_files())
  let topics = match
    @audit.parse_api_spec_levels(root, base, @audit.no_external_files(), depth~) {
    Err(e) => {
      println("adapter-error: " + e)
      @env.exit(2)
      return
    }
    Ok(value) => value
  }
  let elapsed = @async.now() - start
  println(
    "{\"file\":" +
    Json::string(base).stringify() +
    ",\"synthetic\":" +
    (synthetic_bytes > 0).to_string() +
    ",\"bytes\":" +
    bytes.to_string() +
    ",\"topics\":" +
    topics.length().to_string() +
    ",\"refs\":" +
    refs.total().to_string() +
    ",\"refsResolved\":" +
    refs.resolved().to_string() +
    ",\"refFailures\":" +
    refs.failures().length().to_string() +
    ",\"ms\":" +
    elapsed.to_string() +
    "}",
  )
}

///|
fn synthetic_size(args : Array[String]) -> Int32? {
  match args {
    ["--synthetic", value, ..] => {
      let size : Int32 = @string.from_str(value) catch { _ => return None }
      Some(size)
    }
    _ => None
  }
}

///|
/// Read a specification from disk. Only native / wasm have `async/fs`: the package
/// gates every implementation file and its imports to those two targets, so on
/// wasm-gc this becomes a clear error that points at the synthetic mode instead of
/// a compile failure inside the probe.
#cfg(any(target="native", target="wasm"))
async fn read_spec(path : String) -> Result[String, String] {
  let text = @fs.read_text(path) catch { e => return Err(@debug.to_string(e)) }
  Ok(text)
}

///|
#cfg(target="wasm-gc")
fn read_spec(path : String) -> Result[String, String] {
  Err(
    "file mode needs host file IO, which wasm-gc does not have (core async/fs is gated to native / wasm); use --synthetic <chars> instead of " +
    path,
  )
}

///|
/// Build a specification of roughly `target_bytes` characters: one operation per
/// path, each referencing one of sixteen shared parameter components so the `$ref`
/// walk has real targets, plus a description long enough to reach the size.
fn generate_spec(target_bytes : Int32) -> String {
  let head = "{\"openapi\":\"3.1.0\",\"info\":{\"title\":\"Synthetic Fleet API\",\"version\":\"1.0.0\"},\"paths\":{"
  let unit = "Synthetic specification body used to measure the audit pipeline on a large document. "
  let units_per_operation = 64
  let description = StringBuilder()
  for _ in 0..<units_per_operation {
    description.write_string(unit)
  }
  let quoted_description = Json::string(description.to_string()).stringify()
  let body = StringBuilder()
  let mut written = head.length()
  let mut index = 0
  while written < target_bytes {
    let entry = (if index > 0 { "," } else { "" }) +
      "\"/synthetic/" +
      index.to_string() +
      "\":{\"get\":{\"operationId\":" +
      Json::string("op" + index.to_string()).stringify() +
      ",\"summary\":" +
      Json::string("Synthetic operation " + index.to_string()).stringify() +
      ",\"description\":" +
      quoted_description +
      ",\"parameters\":[{\"$ref\":\"#/components/parameters/P" +
      (index % 16).to_string() +
      "\"}],\"responses\":{\"200\":{\"description\":\"ok\"}}}}"
    body.write_string(entry)
    written += entry.length()
    index += 1
  }
  let tail = StringBuilder()
  tail.write_string("},\"components\":{\"parameters\":{")
  for slot in 0..<16 {
    if slot > 0 {
      tail.write_string(",")
    }
    tail.write_string(
      "\"P" +
      slot.to_string() +
      "\":{\"name\":\"p" +
      slot.to_string() +
      "\",\"in\":\"query\",\"schema\":{\"type\":\"string\"}}",
    )
  }
  tail.write_string("}}}")
  head + body.to_string() + tail.to_string()
}
