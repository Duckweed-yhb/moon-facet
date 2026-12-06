///|
fn usage() -> String {
  "usage: moon-facet <source.md> <target.md> [--json]"
}

///|
fn output_for(
  source_path : String,
  source_text : String,
  target_path : String,
  target_text : String,
  json : Bool,
) -> Result[(Int32, String), String] {
  let report = match
    @audit.compare_checked(source_path, source_text, target_path, target_text) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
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
  if args.length() != 3 && args.length() != 4 {
    println(usage())
    @env.exit(2)
    return
  }
  let json = args.length() == 4 && args[3] == "--json"
  if args.length() == 4 && !json {
    println("unknown option: " + args[3])
    println(usage())
    @env.exit(2)
    return
  }
  let source = match read_input(args[1]) {
    Err(e) => {
      println(e)
      @env.exit(2)
      return
    }
    Ok(value) => value
  }
  let target = match read_input(args[2]) {
    Err(e) => {
      println(e)
      @env.exit(2)
      return
    }
    Ok(value) => value
  }
  match output_for(args[1], source, args[2], target, json) {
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
