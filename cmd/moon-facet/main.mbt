///|
fn usage() -> String {
  "usage:\n" +
  "  moon-facet markdown <source> <target> [--json|--sarif] [--baseline FILE]\n" +
  "  moon-facet inventory <required> <actual> [--json|--sarif] [--baseline FILE]\n" +
  "  moon-facet collection <required> <target...> [--json|--sarif] [--baseline FILE]\n" +
  "  moon-facet diff <required> <previous> <current> [--json] [--baseline FILE]\n" +
  "  moon-facet trend <required> <release...> [--json|--sarif]\n" +
  "  moon-facet help-snapshot <required> <actual> [--json|--sarif] [--baseline FILE]\n" +
  "  moon-facet default <source> <target> [--inventory] [--json|--sarif] [--baseline FILE]\n" +
  "\n" +
  "remote inputs (off by default, no network access unless asked):\n" +
  "  --remote      allow http(s) inputs; each URL is fetched with the public\n" +
  "                address policy and resolve-once pinning\n" +
  "  --no-follow   with --remote, refuse redirects instead of following them\n" +
  "  --bearer TOK  with --remote, send Authorization: Bearer TOK (same origin\n" +
  "                only; a cross-origin redirect drops it)\n" +
  "  --cookie N=V  with --remote, send one Cookie header (same origin only)\n" +
  "\n" +
  "input formats: .md (annotated headings), .tsv, .json, .yaml/.yml (capability\n" +
  "list or OpenAPI/AsyncAPI spec)"
}

///|
enum InputMode {
  Markdown
  Inventory
  HelpSnapshot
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
  targets : Array[String]
  collection : Bool
  diff : Bool
  trend : Bool
  mode : InputMode
  format : OutputFormat
  baseline : String?
  remote : Bool
  no_follow : Bool
  headers : Array[(String, String)]
}

///|
fn detect_mode(path : String) -> InputMode? {
  // A query string or fragment does not change the document format.
  let mut cut = path.length()
  for i in 0..<path.length() {
    if path[i] == '?' || path[i] == '#' {
      cut = i
      break
    }
  }
  let lower = path[:cut].to_lower()
  if lower.has_suffix(".md") || lower.has_suffix(".markdown") {
    Some(Markdown)
  } else if lower.has_suffix(".tsv") ||
    lower.has_suffix(".txt") ||
    lower.has_suffix(".json") ||
    lower.has_suffix(".yaml") ||
    lower.has_suffix(".yml") {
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
  let mut subcommand = ""
  let mut index = 1
  if args[1] == "markdown" ||
    args[1] == "inventory" ||
    args[1] == "collection" ||
    args[1] == "diff" ||
    args[1] == "trend" ||
    args[1] == "help-snapshot" {
    subcommand = args[1]
    index = 2
  }
  let positional : Array[String] = []
  let mut json = false
  let mut sarif = false
  let mut baseline : String? = None
  let mut legacy_inventory = false
  let mut remote = false
  let mut no_follow = false
  let mut bearer = false
  let mut cookie = false
  let headers : Array[(String, String)] = []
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
    } else if flag == "--remote" {
      if remote {
        return Err("duplicate option: --remote")
      }
      remote = true
      index += 1
    } else if flag == "--no-follow" {
      if no_follow {
        return Err("duplicate option: --no-follow")
      }
      no_follow = true
      index += 1
    } else if flag == "--bearer" {
      if bearer {
        return Err("duplicate option: --bearer")
      }
      if index + 1 >= args.length() {
        return Err("--bearer requires a token")
      }
      let list = match @remote.bearer_headers(args[index + 1]) {
        Err(e) => return Err(e)
        Ok(v) => v
      }
      for entry in list {
        headers.push(entry)
      }
      bearer = true
      index += 2
    } else if flag == "--cookie" {
      if cookie {
        return Err("duplicate option: --cookie")
      }
      if index + 1 >= args.length() {
        return Err("--cookie requires name=value")
      }
      let pair = args[index + 1]
      let parts = match pair.split_once("=") {
        Some(value) => value
        None => return Err("--cookie requires name=value")
      }
      let (name, value) = parts
      let list = match
        @remote.cookie_headers(name.to_owned(), value.to_owned()) {
        Err(e) => return Err(e)
        Ok(v) => v
      }
      for entry in list {
        headers.push(entry)
      }
      cookie = true
      index += 2
    } else if flag.has_prefix("--") {
      return Err("unknown option: " + flag)
    } else {
      positional.push(flag)
      index += 1
    }
  }
  if json && sarif {
    return Err("--json and --sarif are mutually exclusive")
  }
  if no_follow && !remote {
    return Err("--no-follow requires --remote")
  }
  if !headers.is_empty() && !remote {
    return Err("--bearer and --cookie require --remote")
  }
  let mut collection = false
  let mut diff = false
  let mut trend = false
  let mut mode : InputMode = Markdown
  let mut source = ""
  let mut target = ""
  let targets : Array[String] = []
  match subcommand {
    "markdown" => {
      if positional.length() != 2 {
        return Err(usage())
      }
      source = positional[0]
      target = positional[1]
      mode = Markdown
    }
    "inventory" => {
      if positional.length() != 2 {
        return Err(usage())
      }
      source = positional[0]
      target = positional[1]
      mode = Inventory
    }
    "collection" => {
      if positional.length() < 2 {
        return Err(usage())
      }
      collection = true
      source = positional[0]
      for i in 1..<positional.length() {
        targets.push(positional[i])
      }
      mode = Inventory
    }
    "diff" => {
      if positional.length() != 3 {
        return Err(usage())
      }
      if sarif {
        return Err("diff subcommand supports --json or text output only")
      }
      diff = true
      source = positional[0]
      target = positional[1]
      targets.push(positional[2])
      mode = Inventory
    }
    "trend" => {
      if positional.length() < 2 {
        return Err(usage())
      }
      trend = true
      source = positional[0]
      for i in 1..<positional.length() {
        targets.push(positional[i])
      }
      mode = Inventory
    }
    "help-snapshot" => {
      if positional.length() != 2 {
        return Err(usage())
      }
      source = positional[0]
      target = positional[1]
      mode = HelpSnapshot
    }
    _ => {
      if positional.length() != 2 {
        return Err(usage())
      }
      source = positional[0]
      target = positional[1]
      mode = if legacy_inventory {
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
  }
  let format = if sarif { Sarif } else if json { Json } else { Text }
  Ok({
    source,
    target,
    targets,
    collection,
    diff,
    trend,
    mode,
    format,
    baseline,
    remote,
    no_follow,
    headers,
  })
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
/// Resolve a non-Markdown inventory by file extension. `.json` uses the
/// JSON capability-list adapter; every other suffix uses the strict TSV
/// manifest. Malformed input fails closed and never reports a clean run.
fn parse_inventory_input(
  path : String,
  text : String,
) -> Result[Array[@audit.TopicSpec], String] {
  let lower = path.to_lower()
  if lower.has_suffix(".json") {
    @audit.parse_json_inventory(text)
  } else if lower.has_suffix(".yaml") || lower.has_suffix(".yml") {
    // YAML is read into the same shape dispatch as JSON: one normalization
    // pipeline, one set of identity rules.
    @audit.parse_yaml_inventory(text)
  } else if lower.has_suffix(".md") || lower.has_suffix(".markdown") {
    // A handbook can be the target of an inventory comparison; its annotated
    // headings are the capability list. Strict extraction: a malformed
    // annotation fails instead of being read as a plain heading.
    let occurrences = match @audit.extract_topics_checked(path, text) {
      Err(e) => return Err(e)
      Ok(value) => value
    }
    let topics : Array[@audit.TopicSpec] = []
    for occurrence in occurrences {
      let spec = match
        @audit.TopicSpec::new(occurrence.topic_id(), occurrence.title()) {
        Err(e) => return Err("in " + path + ": " + e)
        Ok(value) => value
      }
      topics.push(spec)
    }
    Ok(topics)
  } else {
    @audit.parse_inventory_manifest(text)
  }
}

///|
fn output_for_snapshot(
  required_path : String,
  required_text : String,
  target_path : String,
  target_text : String,
  format : OutputFormat,
  baseline~ : Array[String] = [],
) -> Result[(Int32, String), String] {
  let required_topics = match
    @audit.parse_help_snapshot_inventory(required_text) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let target_topics = match @audit.parse_help_snapshot_inventory(target_text) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let original = match
    @audit.compare_inventory_checked(
      required_path, required_topics, target_path, target_topics,
    ) {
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
      let source_topics = match
        parse_inventory_input(source_path, source_text) {
        Err(e) => return Err(e)
        Ok(value) => value
      }
      let target_topics = match
        parse_inventory_input(target_path, target_text) {
        Err(e) => return Err(e)
        Ok(value) => value
      }
      @audit.compare_inventory_checked(
        source_path, source_topics, target_path, target_topics,
      )
    }
    HelpSnapshot => Err("internal: help snapshot mode reached shared path")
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
fn output_for_collection(
  required_path : String,
  required_text : String,
  target_paths : Array[String],
  target_texts : Array[String],
  format : OutputFormat,
  baseline~ : Array[String] = [],
) -> Result[(Int32, String), String] {
  let required_topics = match
    parse_inventory_input(required_path, required_text) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let pairs : Array[(String, Array[@audit.TopicSpec])] = []
  for i in 0..<target_paths.length() {
    let topics = match parse_inventory_input(target_paths[i], target_texts[i]) {
      Err(e) => return Err(e)
      Ok(value) => value
    }
    pairs.push((target_paths[i], topics))
  }
  let collection = match
    @audit.compare_collection_checked(required_path, required_topics, pairs) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let applied = collection.apply_baseline(baseline)
  if !applied.1.is_empty() {
    return Err("stale baseline topic ids: " + applied.1.join(", "))
  }
  let report = applied.0
  let output = match format {
    Text => report.to_text()
    Json => report.to_json()
    Sarif => report.to_sarif()
  }
  Ok((if report.is_clean() { 0 } else { 1 }, output))
}

///|
fn output_for_diff(
  required_path : String,
  required_text : String,
  previous_path : String,
  previous_text : String,
  current_path : String,
  current_text : String,
  format : OutputFormat,
  baseline~ : Array[String] = [],
) -> Result[(Int32, String), String] {
  let required_topics = match
    parse_inventory_input(required_path, required_text) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let previous_topics = match
    parse_inventory_input(previous_path, previous_text) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let current_topics = match parse_inventory_input(current_path, current_text) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let previous = match
    @audit.compare_inventory_checked(
      required_path, required_topics, previous_path, previous_topics,
    ) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let current = match
    @audit.compare_inventory_checked(
      required_path, required_topics, current_path, current_topics,
    ) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let applied = current.apply_baseline(baseline)
  let stale = applied.unused_topic_ids()
  let lifecycle = @audit.diff_reports(previous, applied.report(), stale)
  if !stale.is_empty() {
    return Err("stale baseline topic ids: " + stale.join(", "))
  }
  let output = match format {
    Text => lifecycle.to_text()
    Json => lifecycle.to_json()
    Sarif => return Err("diff subcommand does not support SARIF output")
  }
  Ok((if lifecycle.has_open() { 1 } else { 0 }, output))
}

///|
fn output_for_trend(
  required_path : String,
  required_text : String,
  release_paths : Array[String],
  release_texts : Array[String],
  format : OutputFormat,
) -> Result[(Int32, String), String] {
  let required_topics = match
    parse_inventory_input(required_path, required_text) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let pairs : Array[(String, Array[@audit.TopicSpec])] = []
  for i in 0..<release_paths.length() {
    let topics = match
      parse_inventory_input(release_paths[i], release_texts[i]) {
      Err(e) => return Err(e)
      Ok(value) => value
    }
    pairs.push((release_paths[i], topics))
  }
  let report = match
    @audit.build_trend_checked(required_path, required_topics, pairs) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let output = match format {
    Text => report.to_text()
    Json => report.to_json()
    Sarif => report.to_sarif()
  }
  Ok((if report.has_open() { 1 } else { 0 }, output))
}

///|
/// Read one input. Local paths are read from disk. An `http(s)` input is
/// refused unless `--remote` was given, so the default CLI never touches the
/// network; with `--remote` it goes through the pinned public fetcher.
async fn read_input(
  path : String,
  options : CliOptions,
) -> Result[String, String] {
  if @audit.is_http_ref(path) {
    if !options.remote {
      return Err(
        "remote input is disabled by default; pass --remote to fetch " + path,
      )
    }
    let redirects = if options.no_follow {
      @remote.RedirectPolicy::NoFollow
    } else {
      @remote.RedirectPolicy::Follow
    }
    return @remote.fetch_text_pinned(path, redirects~, headers=options.headers)
  }
  Ok(@fs.read_text(path)) catch {
    error => Err("cannot read " + path + ": " + error.to_string())
  }
}

///|
async fn main {
  let args = @env.args()
  if args.length() == 2 && (args[1] == "-h" || args[1] == "--help") {
    println(usage())
    @env.exit(0)
    return
  }
  let options = match parse_args(args) {
    Err(e) => {
      println(e)
      println(usage())
      @env.exit(2)
      return
    }
    Ok(value) => value
  }
  if options.collection {
    let required = match read_input(options.source, options) {
      Err(e) => {
        println(e)
        @env.exit(2)
        return
      }
      Ok(value) => value
    }
    let target_texts : Array[String] = []
    for path in options.targets {
      match read_input(path, options) {
        Err(e) => {
          println(e)
          @env.exit(2)
          return
        }
        Ok(value) => target_texts.push(value)
      }
    }
    let baseline = match options.baseline {
      None => []
      Some(path) =>
        match read_input(path, options) {
          Err(e) => {
            println(e)
            @env.exit(2)
            return
          }
          Ok(text) => parse_baseline(text)
        }
    }
    match
      output_for_collection(
        options.source,
        required,
        options.targets,
        target_texts,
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
    return
  }
  if options.trend {
    let required = match read_input(options.source, options) {
      Err(e) => {
        println(e)
        @env.exit(2)
        return
      }
      Ok(value) => value
    }
    let release_texts : Array[String] = []
    for path in options.targets {
      match read_input(path, options) {
        Err(e) => {
          println(e)
          @env.exit(2)
          return
        }
        Ok(value) => release_texts.push(value)
      }
    }
    match
      output_for_trend(
        options.source,
        required,
        options.targets,
        release_texts,
        options.format,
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
    return
  }
  if options.diff {
    let required = match read_input(options.source, options) {
      Err(e) => {
        println(e)
        @env.exit(2)
        return
      }
      Ok(value) => value
    }
    let previous = match read_input(options.target, options) {
      Err(e) => {
        println(e)
        @env.exit(2)
        return
      }
      Ok(value) => value
    }
    let current = match read_input(options.targets[0], options) {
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
        match read_input(path, options) {
          Err(e) => {
            println(e)
            @env.exit(2)
            return
          }
          Ok(text) => parse_baseline(text)
        }
    }
    match
      output_for_diff(
        options.source,
        required,
        options.target,
        previous,
        options.targets[0],
        current,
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
    return
  }
  let source = match read_input(options.source, options) {
    Err(e) => {
      println(e)
      @env.exit(2)
      return
    }
    Ok(value) => value
  }
  let target = match read_input(options.target, options) {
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
      match read_input(path, options) {
        Err(e) => {
          println(e)
          @env.exit(2)
          return
        }
        Ok(text) => parse_baseline(text)
      }
  }
  match options.mode {
    HelpSnapshot => {
      match
        output_for_snapshot(
          options.source,
          source,
          options.target,
          target,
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
      return
    }
    _ => ()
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
    HelpSnapshot => false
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

///|
test "trend subcommand reports per-topic presence curve" {
  let parsed = parse_args([
    "moon-facet", "trend", "required.tsv", "v1.tsv", "v2.tsv", "--json",
  ]).unwrap()
  assert_true(parsed.trend)
  let gap = output_for_trend(
    "required.tsv",
    "auth\tAuthentication\nbackup\tBackup\n",
    ["v1.tsv", "v2.tsv"],
    ["auth\t认证\n", "auth\t认证\nbackup\t备份\n"],
    Json,
  ).unwrap()
  assert_eq(gap.0, 1)
  assert_true(gap.1.contains("\"present\":[false,true]"))
  let fixed = output_for_trend(
    "required.tsv",
    "auth\tAuthentication\nbackup\tBackup\n",
    ["v1.tsv", "v2.tsv"],
    ["auth\t认证\nbackup\t备份\n", "auth\t认证\nbackup\t备份\n"],
    Text,
  ).unwrap()
  assert_eq(fixed.0, 0)
  let sarif = output_for_trend(
    "required.tsv",
    "auth\tAuthentication\nbackup\tBackup\n",
    ["v1.tsv", "v2.tsv"],
    ["auth\t认证\n", "auth\t认证\nbackup\t备份\n"],
    Sarif,
  ).unwrap()
  assert_eq(sarif.0, 1)
  assert_true(sarif.1.contains("\"version\":\"2.1.0\""))
  assert_true(sarif.1.contains("\"ruleId\":\"missing\""))
}

///|
test "CLI inventory mode accepts JSON capability lists" {
  let required = "{\"capabilities\":[{\"id\":\"auth\",\"title\":\"Authentication\"},{\"id\":\"backup\",\"title\":\"Backup\"}]}"
  let actual = "{\"capabilities\":[{\"id\":\"auth\",\"title\":\"登录\"}]}"
  let result = output_for(
    "required.json",
    required,
    "actual.json",
    actual,
    Inventory,
    Json,
  ).unwrap()
  assert_eq(result.0, 1)
  assert_true(result.1.contains("\"kind\":\"missing\""))
  assert_true(
    output_for("r.json", "{bad", "a.json", actual, Inventory, Text) is Err(_),
  )
}

///|
test "collection subcommand accepts many target inventories" {
  let parsed = parse_args([
    "moon-facet", "collection", "required.tsv", "zh.tsv", "en.tsv", "--json",
  ]).unwrap()
  assert_true(parsed.collection)
  assert_eq(parsed.targets, ["zh.tsv", "en.tsv"])
  let result = output_for_collection(
    "required.tsv",
    "auth\tAuthentication\nbackup\tBackup\n",
    ["zh.tsv", "en.tsv"],
    ["auth\t认证\n", "auth\t登录\nbackup\t备份\n"],
    Json,
  ).unwrap()
  assert_eq(result.0, 1)
  assert_true(result.1.contains("\"covered_in_all\":1"))
  assert_true(result.1.contains("\"covered_in_any\":2"))
}

///|
test "diff subcommand reports lifecycle between two releases" {
  let parsed = parse_args([
    "moon-facet", "diff", "required.tsv", "prev.tsv", "curr.tsv", "--json",
  ]).unwrap()
  assert_true(parsed.diff)
  let required = "auth\tAuthentication\nbackup\tBackup\nexport\tExport\n"
  let previous = "auth\t认证\n"
  let current = "auth\t登录\nexport\t导出\naudit\t审计\n"
  let result = output_for_diff(
    "required.tsv",
    required,
    "prev.tsv",
    previous,
    "curr.tsv",
    current,
    Json,
  ).unwrap()
  assert_eq(result.0, 1)
  assert_true(result.1.contains("\"state\":\"still_open\""))
  assert_true(result.1.contains("\"state\":\"resolved\""))
  assert_true(result.1.contains("\"state\":\"new\""))
  let improved = output_for_diff(
    "required.tsv",
    required,
    "prev.tsv",
    previous,
    "curr.tsv",
    "auth\t认证\nbackup\t备份\nexport\t导出\n",
    Text,
  ).unwrap()
  assert_eq(improved.0, 0)
}

///|
/// End-to-end corpus: one capability inventory written as a Chinese handbook and
/// an English handbook, with translated titles, reordered chapters and different
/// heading levels. Nothing changed in capability terms, so the comparison must be
/// clean; deleting one real capability from the next version must name that id.
/// The API target is YAML, so this also proves the YAML reader reaches the same
/// comparison path as the JSON one.
async test "corpus: translation and chapter moves are not gaps, a deleted capability is" {
  let dir = "examples/corpus/"
  let read = async fn(name : String) -> String {
    let path = dir + name
    let text = @fs.read_text(path) catch {
      _ => fail("corpus file is missing: " + path)
    }
    text
  }
  let required = read("required.topics.tsv")
  let zh = read("handbook-zh.md")
  let en = read("handbook-en.md")
  let zh_v5 = read("handbook-zh-v0.5.md")
  let (clean_code, clean_out) = output_for_collection(
    dir + "required.topics.tsv",
    required,
    [dir + "handbook-zh.md", dir + "handbook-en.md"],
    [zh, en],
    Text,
  ).unwrap()
  assert_eq(clean_code, 0)
  assert_true(clean_out.contains("14/14 covered in all"))
  let (gap_code, gap_out) = output_for_collection(
    dir + "required.topics.tsv",
    required,
    [dir + "handbook-zh-v0.5.md"],
    [zh_v5],
    Text,
  ).unwrap()
  assert_eq(gap_code, 1)
  assert_true(gap_out.contains("missing topic restore-point"))
  assert_true(gap_out.contains("handbook-zh-v0.5.md"))
  // The section retitled in 0.5 keeps its id, so it is not reported at all.
  assert_false(gap_out.contains("manual-restore"))
  let api_required = read("required-api.topics.tsv")
  let (api_clean, api_clean_out) = output_for(
    dir + "required-api.topics.tsv",
    api_required,
    dir + "api-v0.4.yaml",
    read("api-v0.4.yaml"),
    Inventory,
    Text,
  ).unwrap()
  assert_eq(api_clean, 0)
  assert_true(api_clean_out.contains("6/6 topics covered"))
  let (api_gap, api_gap_out) = output_for(
    dir + "required-api.topics.tsv",
    api_required,
    dir + "api-v0.5.yaml",
    read("api-v0.5.yaml"),
    Inventory,
    Text,
  ).unwrap()
  assert_eq(api_gap, 1)
  assert_true(
    api_gap_out.contains("missing topic post-backups-param-backup-id-restore"),
  )
}

///|
test "CLI remote authentication flags fail closed without --remote" {
  assert_true(
    parse_args(["moon-facet", "a.json", "b.json", "--bearer", "token"])
    is Err(_),
  )
  assert_true(
    parse_args(["moon-facet", "a.json", "b.json", "--cookie", "session=1"])
    is Err(_),
  )
  let parsed = parse_args([
    "moon-facet", "collection", "https://example.com/a.tsv", "https://example.com/b.tsv",
    "--remote", "--bearer", "tok", "--cookie", "session=abc",
  ]).unwrap()
  assert_eq(parsed.headers, [
    ("Authorization", "Bearer tok"),
    ("Cookie", "session=abc"),
  ])
  assert_true(
    parse_args([
      "moon-facet", "a.json", "b.json", "--remote", "--bearer", "a", "--bearer",
      "b",
    ])
    is Err(_),
  )
  assert_true(
    parse_args([
      "moon-facet", "a.json", "b.json", "--remote", "--cookie", "no-equals-sign",
    ])
    is Err(_),
  )
  assert_true(
    parse_args([
      "moon-facet", "a.json", "b.json", "--remote", "--cookie", "s=a;b",
    ])
    is Err(_),
  )
  assert_true(
    parse_args(["moon-facet", "a.json", "b.json", "--remote", "--bearer"])
    is Err(_),
  )
}
