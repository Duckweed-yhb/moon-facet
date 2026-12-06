///|
fn usage() -> String {
  "usage: moon-facet <source.md> <target.md> [--json] [--baseline FILE]"
}

///|
struct CliOptions {
  source : String
  target : String
  json : Bool
  baseline : String?
}

///|
fn parse_args(args : Array[String]) -> Result[CliOptions, String] {
  if args.length() < 3 {
    return Err(usage())
  }
  let mut json = false
  let mut baseline : String? = None
  let mut index = 3
  while index < args.length() {
    if args[index] == "--json" {
      if json {
        return Err("duplicate option: --json")
      }
      json = true
      index += 1
    } else if args[index] == "--baseline" {
      if baseline is Some(_) {
        return Err("duplicate option: --baseline")
      }
      if index + 1 >= args.length() {
        return Err("--baseline requires a file")
      }
      baseline = Some(args[index + 1])
      index += 2
    } else {
      return Err("unknown option: " + args[index])
    }
  }
  Ok({ source: args[1], target: args[2], json, baseline, })
}

///|
fn parse_baseline(text : String) -> Array[String] {
  let ids : Array[String] = []
  for view in text.split("\n") {
    let id = view.trim().to_owned()
    if id != "" && !id.has_prefix("#") {
      ids.push(id)
    }
  }
  ids
}

///|
fn output_for(
  source_path : String,
  source_text : String,
  target_path : String,
  target_text : String,
  json : Bool,
  baseline~ : Array[String] = [],
) -> Result[(Int32, String), String] {
  let original = match
    @audit.compare_checked(source_path, source_text, target_path, target_text) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let applied = original.apply_baseline(baseline)
  if !applied.unused_topic_ids().is_empty() {
    return Err(
      "stale baseline topic ids: " + applied.unused_topic_ids().join(", "),
    )
  }
  let report = applied.report()
  let output = if json { report.to_json() } else { report.to_text() }
  Ok((if report.is_clean() { 0 } else { 1 }, output))
}

///|
async fn read_input(path : String) -> Result[String, String] {
  Ok(@fs.read_text(path)) catch {
    error => Err("cannot read " + path + ": " + error.to_string())
  }
}

///|
async fn main {
  let args = @env.args()
  let options = match parse_args(args) {
    Err(e) => {
      println(e)
      println(usage())
      @env.exit(2)
      return
    }
    Ok(value) => value
  }
  let source = match read_input(options.source) {
    Err(e) => {
      println(e)
      @env.exit(2)
      return
    }
    Ok(value) => value
  }
  let target = match read_input(options.target) {
    Err(e) => {
      println(e)
      @env.exit(2)
      return
    }
    Ok(value) => value
  }
  let baseline = match options.baseline {
    None => []
    Some(path) =>
      match read_input(path) {
        Err(e) => {
          println(e)
          @env.exit(2)
          return
        }
        Ok(text) => parse_baseline(text)
      }
  }
  match
    output_for(
      options.source,
      source,
      options.target,
      target,
      options.json,
      baseline~,
    ) {
    Err(e) => {
      println(e)
      @env.exit(2)
    }
    Ok((code, output)) => {
      println(output)
      if code != 0 {
        @env.exit(code)
      }
    }
  }
}

///|
test "CLI output uses stable exit codes and supports JSON" {
  let clean = output_for(
    "a.md", "# A {#a}\n", "b.md", "# Renamed {#a}\n", false,
  ).unwrap()
  assert_eq(clean.0, 0)
  let gap = output_for(
    "a.md", "# A {#a}\n# B {#b}\n", "b.md", "# A {#a}\n", true,
  ).unwrap()
  assert_eq(gap.0, 1)
  assert_true(gap.1.contains("\"clean\":false"))
}

///|
test "CLI parses baseline files and rejects stale suppressions" {
  let parsed = parse_args([
    "moon-facet", "a.md", "b.md", "--baseline", "known.txt", "--json",
  ]).unwrap()
  assert_eq(parsed.baseline, Some("known.txt"))
  assert_true(parsed.json)
  assert_eq(parse_baseline("# accepted\nmissing\n\n"), ["missing"])
  let suppressed = output_for("a.md", "# A {#a}\n", "b.md", "", false, baseline=[
    "a",
  ]).unwrap()
  assert_eq(suppressed.0, 0)
  assert_true(
    output_for("a.md", "# A {#a}\n", "b.md", "# A {#a}\n", false, baseline=["a"])
    is Err(_),
  )
}
