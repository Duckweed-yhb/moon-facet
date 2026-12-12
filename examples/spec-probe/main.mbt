///|
/// Reusable probe for large specification runs (native / wasm / wasm-gc, never CI).
///
/// It exists so the 14 MB GitHub REST archive measurements can be repeated instead
/// of trusted from a deleted one-off probe: point it at a specification file and it
/// prints one JSON line with the document size, the number of operations turned
/// into capabilities, how many `$ref` nodes resolved, and the wall-clock time.
///
/// Relative external references fail closed here (no reference directory is
/// loaded), which is the right default for the archive specs: their references
/// are all internal `#/...` pointers.
///
/// Run: `moon run examples/spec-probe --target native -- path/to/spec.json`
async fn main {
  let args = @env.args()[1:]
  guard args is [path, ..] else {
    println("usage: spec-probe <spec.json> [schema]")
    @env.exit(2)
    return
  }
  let depth = if args.contains("schema") {
    @audit.SpecDepth::Schema
  } else {
    @audit.SpecDepth::Operations
  }
  let text = @fs.read_text(path) catch {
    e => {
      println("read-error: " + @debug.to_string(e))
      @env.exit(2)
      return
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
  let refs = @audit.audit_refs(root, path, @audit.no_external_files())
  let topics = match
    @audit.parse_api_spec_levels(root, path, @audit.no_external_files(), depth~) {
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
    Json::string(path).stringify() +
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
