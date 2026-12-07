///|
fn usage() -> String {
  "usage:\n" +
  "  moon-facet markdown <source> <target> [--json|--sarif] [--baseline FILE]\n" +
  "  moon-facet inventory <required> <actual> [--json|--sarif] [--baseline FILE]\n" +
  "  moon-facet <source> <target> [--inventory] [--json|--sarif] [--baseline FILE]"
}

///|
enum InputMode {
  Markdown
  Inventory
}

///|
enum OutputFormat {
  Text
  Json
  Sarif
}

///|
struct CliOptions {
  source : String
  target : String
  mode : InputMode
  format : OutputFormat
  baseline : String?
}

///|
fn detect_mode(path : String) -> InputMode? {
  let lower = path.to_lower()
  if lower.has_suffix(".md") || lower.has_suffix(".markdown") {
    Some(Markdown)
  } else if lower.has_suffix(".tsv") ||
    lower.has_suffix(".txt") ||
    lower.has_suffix(".json") {
    Some(Inventory)
  } else {
    None
  }
}

///|
fn parse_args(args : Array[String]) -> Result[CliOptions, String] {
  if args.length() < 3 {
    return Err(usage())
  }
  let mut source = ""
  let mut target = ""
  let mut mode : InputMode? = None
  let mut rest_start = 3
  if args[1] == "markdown" || args[1] == "inventory" {
    if args.length() < 4 {
      return Err(usage())
    }
    source = args[2]
    target = args[3]
    mode = Some(if args[1] == "markdown" { Markdown } else { Inventory })
    rest_start = 4
  } else {
    source = args[1]
    target = args[2]
  }
  let mut json = false
  let mut sarif = false
  let mut baseline : String? = None
  let mut legacy_inventory = false
  let mut index = rest_start
  while index < args.length() {
    let flag = args[index]
    if flag == "--json" {
      if json {
        return Err("duplicate option: --json")
      }
      json = true
      index += 1
    } else if flag == "--sarif" {
      if sarif {
        return Err("duplicate option: --sarif")
      }
      sarif = true
      index += 1
    } else if flag == "--inventory" {
      if legacy_inventory {
        return Err("duplicate option: --inventory")
      }
      legacy_inventory = true
      index += 1
    } else if flag == "--baseline" {
      if baseline is Some(_) {
        return Err("duplicate option: --baseline")
      }
      if index + 1 >= args.length() {
        return Err("--baseline requires a file")
      }
      baseline = Some(args[index + 1])
      index += 2
    } else {
      return Err("unknown option: " + flag)
    }
  }
  if json && sarif {
    return Err("--json and --sarif are mutually exclusive")
  }
  let resolved_mode = match mode {
    Some(value) => value
    None =>
      if legacy_inventory {
        Inventory
      } else {
        match detect_mode(source) {
          Some(value) => value
          None =>
            return Err(
              "cannot infer input format; use markdown/inventory subcommand or --inventory",
            )
        }
      }
  }
  let format = if sarif { Sarif } else if json { Json } else { Text }
  Ok({ source, target, mode: resolved_mode, format, baseline, })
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
  mode : InputMode,
  format : OutputFormat,
  baseline~ : Array[String] = [],
) -> Result[(Int32, String), String] {
  let compared : Result[@audit.CoverageReport, String] = match mode {
    Markdown =>
      @audit.compare_checked(source_path, source_text, target_path, target_text)
    Inventory => {
      let source_topics = match @audit.parse_inventory_manifest(source_text) {
        Err(e) => return Err(e)
        Ok(value) => value
      }
      let target_topics = match @audit.parse_inventory_manifest(target_text) {
        Err(e) => return Err(e)
        Ok(value) => value
      }
      @audit.compare_inventory_checked(
        source_path, source_topics, target_path, target_topics,
      )
    }
  }
  let original = match compared {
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
  let output = match format {
    Text => report.to_text()
    Json => report.to_json()
    Sarif => report.to_sarif()
  }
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
      options.mode,
      options.format,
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
fn is_markdown(mode : InputMode) -> Bool {
  match mode {
    Markdown => true
    Inventory => false
  }
}

///|
fn is_sarif(format : OutputFormat) -> Bool {
  match format {
    Sarif => true
    _ => false
  }
}

///|
fn is_json(format : OutputFormat) -> Bool {
  match format {
    Json => true
    _ => false
  }
}

///|
test "CLI subcommands resolve mode and support JSON and SARIF" {
  let markdown = parse_args(["moon-facet", "markdown", "a.md", "b.md", "--json"]).unwrap()
  assert_true(is_markdown(markdown.mode))
  assert_true(is_json(markdown.format))
  let inventory = parse_args([
    "moon-facet", "inventory", "required.tsv", "actual.tsv", "--sarif",
  ]).unwrap()
  assert_true(!is_markdown(inventory.mode))
  assert_true(is_sarif(inventory.format))
  let clean = output_for(
    "a.md",
    "# A {#a}\n",
    "b.md",
    "# Renamed {#a}\n",
    Markdown,
    Text,
  ).unwrap()
  assert_eq(clean.0, 0)
  let gap = output_for(
    "a.md",
    "# A {#a}\n# B {#b}\n",
    "b.md",
    "# A {#a}\n",
    Markdown,
    Json,
  ).unwrap()
  assert_eq(gap.0, 1)
  assert_true(gap.1.contains("\"clean\":false"))
  let sarif = output_for(
    "a.md",
    "# A {#a}\n# B {#b}\n",
    "b.md",
    "# A {#a}\n",
    Markdown,
    Sarif,
  ).unwrap()
  assert_true(sarif.1.contains("\"version\":\"2.1.0\""))
  assert_true(sarif.1.contains("\"ruleId\":\"missing\""))
}

///|
test "CLI rejects duplicate flags, mixed output formats and unknown options" {
  assert_true(
    parse_args(["moon-facet", "a.md", "b.md", "--json", "--json"]) is Err(_),
  )
  assert_true(
    parse_args(["moon-facet", "a.md", "b.md", "--json", "--sarif"]) is Err(_),
  )
  assert_true(parse_args(["moon-facet", "a.md", "b.md", "--bogus"]) is Err(_))
  assert_true(
    parse_args(["moon-facet", "a.md", "b.md", "--baseline"]) is Err(_),
  )
}

///|
test "CLI parses baseline files and rejects stale suppressions" {
  let parsed = parse_args([
    "moon-facet", "markdown", "a.md", "b.md", "--baseline", "known.txt", "--json",
  ]).unwrap()
  assert_eq(parsed.baseline, Some("known.txt"))
  assert_true(is_json(parsed.format))
  assert_eq(parse_baseline("# accepted\nmissing\n\n"), ["missing"])
  let suppressed = output_for(
    "a.md",
    "# A {#a}\n",
    "b.md",
    "",
    Markdown,
    Text,
    baseline=["a"],
  ).unwrap()
  assert_eq(suppressed.0, 0)
  assert_true(
    output_for("a.md", "# A {#a}\n", "b.md", "# A {#a}\n", Markdown, Text, baseline=[
      "a",
    ])
    is Err(_),
  )
}

///|
test "CLI inventory mode compares portable manifests" {
  let parsed = parse_args([
    "moon-facet", "inventory", "expected.tsv", "actual.tsv", "--json",
  ]).unwrap()
  assert_true(!is_markdown(parsed.mode))
  let clean = output_for(
    "expected.tsv",
    "auth\tAuthentication\nbackup\tBackup\n",
    "actual.tsv",
    "auth\t认证\nbackup\t备份\n",
    Inventory,
    Json,
  ).unwrap()
  assert_eq(clean.0, 0)
  assert_true(clean.1.contains("\"clean\":true"))
  assert_true(output_for("a", "", "b", "", Inventory, Text) is Err(_))
}

///|
test "legacy two-file form infers format from extension" {
  let tsv = parse_args(["moon-facet", "required.tsv", "actual.json"]).unwrap()
  assert_true(!is_markdown(tsv.mode))
  let md = parse_args(["moon-facet", "source.md", "target.md"]).unwrap()
  assert_true(is_markdown(md.mode))
  assert_true(parse_args(["moon-facet", "source", "target"]) is Err(_))
}
