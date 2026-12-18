///|
fn usage() -> String {
  "usage:\n" +
  "  moon-facet markdown <source> <target> [--json|--sarif] [--baseline FILE]\n" +
  "  moon-facet inventory <required> <actual> [--json|--sarif] [--baseline FILE]\n" +
  "  moon-facet lock <source> [--out FILE] [--format MODE]\n" +
  "  moon-facet collection <required> <target...> [--json|--sarif] [--baseline FILE]\n" +
  "  moon-facet diff <required> <previous> <current> [--json] [--baseline FILE]\n" +
  "  moon-facet trend <required> <release...> [--json|--sarif]\n" +
  "  moon-facet help-snapshot <required> <actual> [--json|--sarif] [--baseline FILE]\n" +
  "  moon-facet default <source> <target> [--inventory] [--json|--sarif] [--baseline FILE]\n" +
  "\n" +
  "lock subcommand:\n" +
  "  moon-facet lock <source> normalizes the source inventory into a sorted\n" +
  "  facet.lock.json (schema version, hash algorithm version, content hash,\n" +
  "  topic id/source/optional required); --out FILE overrides the output path\n" +
  "\n" +
  "baseline files:\n" +
  "  --baseline FILE  a text list of accepted topic ids suppresses matching issues\n" +
  "                   (stale entries exit 2); a facet.lock.json lockfile switches to\n" +
  "                   lock comparison: missing exits 1, added is listed (exit 0) and\n" +
  "                   baseline-drift exits 3\n" +
  "\n" +
  "remote inputs (off by default, no network access unless asked):\n" +
  "  --remote      allow http(s) inputs; each URL is fetched with the public\n" +
  "                address policy and resolve-once pinning\n" +
  "  --no-follow   with --remote, refuse redirects instead of following them\n" +
  "  --bearer TOK  with --remote, send Authorization: Bearer TOK (same origin\n" +
  "                only; a cross-origin redirect drops it)\n" +
  "  --cookie N=V  with --remote, send one Cookie header (same origin only)\n" +
  "\n" +
  "input formats: .md/.markdown (annotated Markdown headings), .rst (annotated\n" +
  "reStructuredText headings), .adoc (AsciiDoc title/attribute-entry subset),\n" +
  ".tsv, .json, .yaml/.yml (capability list or OpenAPI/AsyncAPI spec)\n" +
  "\n" +
  "  --format MODE  capability-document format override: markdown, rst or adoc\n" +
  "                 (default: infer .md/.markdown vs .rst vs .adoc)\n" +
  "\n" +
  "specification inputs:\n" +
  "  --ref-dir DIR      resolve relative $ref files from the JSON/YAML documents\n" +
  "                     under DIR (parsed up front; a reference pointing outside\n" +
  "                     DIR still fails closed)\n" +
  "  --spec-depth MODE  operations (default) or schema; schema adds one capability\n" +
  "                     per parameter, request-body field and response field, so a\n" +
  "                     contract-level removal is a missing capability id"
}

///|
enum InputMode {
  Markdown
  Rst
  Adoc
  Inventory
  HelpSnapshot
}

///|
enum DocFormat {
  MarkdownDoc
  RstDoc
  AdocDoc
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
  lock : Bool
  out_path : String?
  remote : Bool
  no_follow : Bool
  headers : Array[(String, String)]
  ref_dir : String?
  depth : @audit.SpecDepth
  doc_format : DocFormat?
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
  } else if lower.has_suffix(".rst") {
    Some(Rst)
  } else if lower.has_suffix(".adoc") {
    Some(Adoc)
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
    args[1] == "lock" ||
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
  let mut lock = false
  let mut out_path : String? = None
  let mut legacy_inventory = false
  let mut remote = false
  let mut no_follow = false
  let mut bearer = false
  let mut cookie = false
  let mut ref_dir : String? = None
  let mut depth = @audit.SpecDepth::Operations
  let mut doc_format : DocFormat? = None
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
    } else if flag == "--out" {
      if out_path is Some(_) {
        return Err("duplicate option: --out")
      }
      if index + 1 >= args.length() {
        return Err("--out requires a file")
      }
      out_path = Some(args[index + 1])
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
    } else if flag == "--ref-dir" {
      if ref_dir is Some(_) {
        return Err("duplicate option: --ref-dir")
      }
      if index + 1 >= args.length() {
        return Err("--ref-dir requires a directory")
      }
      ref_dir = Some(args[index + 1])
      index += 2
    } else if flag == "--format" {
      if doc_format is Some(_) {
        return Err("duplicate option: --format")
      }
      if index + 1 >= args.length() {
        return Err("--format requires markdown, rst or adoc")
      }
      let value = args[index + 1].to_lower()
      if value == "markdown" || value == "md" {
        doc_format = Some(MarkdownDoc)
      } else if value == "rst" || value == "restructuredtext" {
        doc_format = Some(RstDoc)
      } else if value == "adoc" {
        doc_format = Some(AdocDoc)
      } else {
        return Err("--format must be markdown, rst or adoc")
      }
      index += 2
    } else if flag == "--spec-depth" {
      if index + 1 >= args.length() {
        return Err("--spec-depth requires schema or operations")
      }
      let value = args[index + 1].to_lower()
      if value == "schema" {
        depth = @audit.SpecDepth::Schema
      } else if value == "operations" {
        depth = @audit.SpecDepth::Operations
      } else {
        return Err("--spec-depth must be schema or operations")
      }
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
      mode = match doc_format {
        Some(RstDoc) => Rst
        Some(AdocDoc) => Adoc
        _ => Markdown
      }
    }
    "inventory" => {
      if positional.length() != 2 {
        return Err(usage())
      }
      source = positional[0]
      target = positional[1]
      mode = Inventory
    }
    "lock" => {
      if positional.length() != 1 {
        return Err(usage())
      }
      lock = true
      source = positional[0]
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
        match doc_format {
          Some(MarkdownDoc) => Markdown
          Some(RstDoc) => Rst
          Some(AdocDoc) => Adoc
          None =>
            match detect_mode(source) {
              Some(value) => value
              None =>
                return Err(
                  "cannot infer input format; use markdown/inventory subcommand, --inventory, or --format markdown|rst|adoc",
                )
            }
        }
      }
    }
  }
  if lock && (json || sarif || legacy_inventory || baseline is Some(_)) {
    return Err(
      "lock subcommand supports --out, --format, --ref-dir and --spec-depth only",
    )
  }
  if !lock && out_path is Some(_) {
    return Err("--out is only valid with the lock subcommand")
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
    lock,
    out_path,
    remote,
    no_follow,
    headers,
    ref_dir,
    depth,
    doc_format,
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
enum BaselineInput {
  AcceptedIds(Array[String])
  LockBaseline(@audit.TopicLock)
}

///|
/// Classify `--baseline` by file name and content. A `.lock.json` file (or
/// any JSON object baseline) is parsed strictly as a lockfile; every other
/// file keeps the historical accepted-topic-id list behavior.
fn parse_baseline_input(
  path : String,
  text : String,
) -> Result[BaselineInput, String] {
  let lower = path.to_lower()
  let trimmed = text.trim().to_owned()
  if lower.has_suffix(".lock.json") || trimmed.has_prefix("{") {
    match @audit.parse_topic_lock(text) {
      Err(e) => Err(e)
      Ok(lock) => Ok(LockBaseline(lock))
    }
  } else {
    Ok(AcceptedIds(parse_baseline(text)))
  }
}

///|
async fn read_baseline(options : CliOptions) -> Result[BaselineInput, String] {
  match options.baseline {
    None => Ok(AcceptedIds([]))
    Some(path) => {
      let text = match read_input(path, options) {
        Err(e) => return Err(e)
        Ok(value) => value
      }
      parse_baseline_input(path, text)
    }
  }
}

///|
/// Resolve a non-Markdown inventory by file extension. `.json` uses the
/// JSON capability-list adapter; every other suffix uses the strict TSV
/// manifest. Malformed input fails closed and never reports a clean run.
fn parse_inventory_input(
  path : String,
  text : String,
  ctx~ : SpecContext = empty_spec_context(),
) -> Result[Array[@audit.TopicSpec], String] {
  let lower = path.to_lower()
  if lower.has_suffix(".json") {
    @audit.parse_json_inventory_with(
      text,
      path,
      spec_loader(ctx),
      depth=ctx.depth,
    )
  } else if lower.has_suffix(".yaml") || lower.has_suffix(".yml") {
    // YAML is read into the same shape dispatch as JSON: one normalization
    // pipeline, one set of identity rules.
    @audit.parse_yaml_inventory_with(
      text,
      path,
      spec_loader(ctx),
      depth=ctx.depth,
    )
  } else if lower.has_suffix(".md") ||
    lower.has_suffix(".markdown") ||
    lower.has_suffix(".rst") ||
    lower.has_suffix(".adoc") {
    // A handbook can be the target of an inventory comparison; its annotated
    // headings are the capability list. Strict extraction: a malformed
    // annotation fails instead of being read as a plain heading. An explicit
    // --format overrides extension-based Markdown/RST/AsciiDoc detection.
    let extracted = match ctx.doc_format {
      Some(AdocDoc) => @audit.extract_topics_adoc_checked(path, text)
      Some(RstDoc) => @audit.extract_topics_rst_checked(path, text)
      Some(MarkdownDoc) => @audit.extract_topics_checked(path, text)
      None =>
        if lower.has_suffix(".adoc") {
          @audit.extract_topics_adoc_checked(path, text)
        } else if lower.has_suffix(".rst") {
          @audit.extract_topics_rst_checked(path, text)
        } else {
          @audit.extract_topics_checked(path, text)
        }
    }
    let occurrences = match extracted {
      Err(e) => return Err(e)
      Ok(value) => value
    }
    let topics : Array[@audit.TopicSpec] = []
    for occurrence in occurrences {
      let since = match occurrence.since() {
        Some(value) => value
        None => ""
      }
      let changed = match occurrence.changed() {
        Some(value) => value
        None => ""
      }
      let deprecated = match occurrence.deprecated() {
        Some(value) => value
        None => ""
      }
      let spec = match
        @audit.TopicSpec::new(
          occurrence.topic_id(),
          occurrence.title(),
          since~,
          changed~,
          deprecated~,
        ) {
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
  lock~ : @audit.TopicLock? = None,
) -> Result[(Int32, String), String] {
  if lock is Some(baseline_lock) {
    let required_topics = match
      @audit.parse_help_snapshot_inventory(required_text) {
      Err(e) => return Err(e)
      Ok(value) => value
    }
    let target_topics = match
      @audit.parse_help_snapshot_inventory(target_text) {
      Err(e) => return Err(e)
      Ok(value) => value
    }
    let report = match
      @audit.compare_topic_lock(
        baseline_lock, required_path, required_topics, target_topics,
      ) {
      Err(e) => return Err(e)
      Ok(value) => value
    }
    let output = match format {
      Text => report.to_text()
      Json => report.to_json()
      Sarif => report.to_sarif()
    }
    return Ok((report.exit_code(), output))
  }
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
fn specs_from_occurrences(
  extracted : Result[Array[@audit.TopicOccurrence], String],
) -> Result[Array[@audit.TopicSpec], String] {
  let occurrences = match extracted {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let topics : Array[@audit.TopicSpec] = []
  for occurrence in occurrences {
    let since = match occurrence.since() {
      Some(value) => value
      None => ""
    }
    let changed = match occurrence.changed() {
      Some(value) => value
      None => ""
    }
    let deprecated = match occurrence.deprecated() {
      Some(value) => value
      None => ""
    }
    let spec = match
      @audit.TopicSpec::new(
        occurrence.topic_id(),
        occurrence.title(),
        since~,
        changed~,
        deprecated~,
      ) {
      Err(e) => return Err(e)
      Ok(value) => value
    }
    topics.push(spec)
  }
  Ok(topics)
}

///|
fn topic_specs_for_mode(
  path : String,
  text : String,
  mode : InputMode,
  ctx : SpecContext,
) -> Result[Array[@audit.TopicSpec], String] {
  match mode {
    HelpSnapshot => @audit.parse_help_snapshot_inventory(text)
    Inventory => parse_inventory_input(path, text, ctx~)
    Markdown =>
      specs_from_occurrences(@audit.extract_topics_checked(path, text))
    Rst => specs_from_occurrences(@audit.extract_topics_rst_checked(path, text))
    Adoc =>
      specs_from_occurrences(@audit.extract_topics_adoc_checked(path, text))
  }
}

///|
/// Lockfile baseline comparison for two-input modes: the baseline lockfile
/// supplies the expected ids, the current source manifest supplies source and
/// required metadata for drift checks, and the target supplies coverage.
fn output_for_lock(
  source_path : String,
  source_text : String,
  target_path : String,
  target_text : String,
  mode : InputMode,
  format : OutputFormat,
  baseline : @audit.TopicLock,
  ctx~ : SpecContext = empty_spec_context(),
) -> Result[(Int32, String), String] {
  let source_topics = match
    topic_specs_for_mode(source_path, source_text, mode, ctx) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let target_topics = match
    topic_specs_for_mode(target_path, target_text, mode, ctx) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let report = match
    @audit.compare_topic_lock(
      baseline, source_path, source_topics, target_topics,
    ) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let output = match format {
    Text => report.to_text()
    Json => report.to_json()
    Sarif => report.to_sarif()
  }
  Ok((report.exit_code(), output))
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
  ctx~ : SpecContext = empty_spec_context(),
  lock~ : @audit.TopicLock? = None,
) -> Result[(Int32, String), String] {
  if lock is Some(baseline_lock) {
    return output_for_lock(
      source_path,
      source_text,
      target_path,
      target_text,
      mode,
      format,
      baseline_lock,
      ctx~,
    )
  }
  let compared : Result[@audit.CoverageReport, String] = match mode {
    Markdown =>
      @audit.compare_checked(source_path, source_text, target_path, target_text)
    Rst =>
      @audit.compare_rst_checked(
        source_path, source_text, target_path, target_text,
      )
    Adoc =>
      @audit.compare_adoc_checked(
        source_path, source_text, target_path, target_text,
      )
    Inventory => {
      let source_topics = match
        parse_inventory_input(source_path, source_text, ctx~) {
        Err(e) => return Err(e)
        Ok(value) => value
      }
      let target_topics = match
        parse_inventory_input(target_path, target_text, ctx~) {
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
  ctx~ : SpecContext = empty_spec_context(),
) -> Result[(Int32, String), String] {
  let required_topics = match
    parse_inventory_input(required_path, required_text, ctx~) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let pairs : Array[(String, Array[@audit.TopicSpec])] = []
  for i in 0..<target_paths.length() {
    let topics = match
      parse_inventory_input(target_paths[i], target_texts[i], ctx~) {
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
  ctx~ : SpecContext = empty_spec_context(),
) -> Result[(Int32, String), String] {
  let required_topics = match
    parse_inventory_input(required_path, required_text, ctx~) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let previous_topics = match
    parse_inventory_input(previous_path, previous_text, ctx~) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let current_topics = match
    parse_inventory_input(current_path, current_text, ctx~) {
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
  ctx~ : SpecContext = empty_spec_context(),
) -> Result[(Int32, String), String] {
  let required_topics = match
    parse_inventory_input(required_path, required_text, ctx~) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let pairs : Array[(String, Array[@audit.TopicSpec])] = []
  for i in 0..<release_paths.length() {
    let topics = match
      parse_inventory_input(release_paths[i], release_texts[i], ctx~) {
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
  // `--ref-dir` is loaded once, up front: the `$ref` loader is synchronous while
  // file IO is not, so the directory is parsed eagerly and the loader becomes a
  // lookup. A reference outside the directory still fails closed.
  let ctx : SpecContext = match options.ref_dir {
    None =>
      { refs: None, depth: options.depth, doc_format: options.doc_format, }
    Some(dir) => {
      let refs = match load_ref_dir(dir) {
        Err(e) => {
          println(e)
          @env.exit(2)
          return
        }
        Ok(value) => value
      }
      {
        refs: Some(refs),
        depth: options.depth,
        doc_format: options.doc_format,
      }
    }
  }
  if options.lock {
    let source = match read_input(options.source, options) {
      Err(e) => {
        println(e)
        @env.exit(2)
        return
      }
      Ok(value) => value
    }
    let topics = match parse_inventory_input(options.source, source, ctx~) {
      Err(e) => {
        println(e)
        @env.exit(2)
        return
      }
      Ok(value) => value
    }
    let lock = match @audit.build_topic_lock(options.source, source, topics) {
      Err(e) => {
        println(e)
        @env.exit(2)
        return
      }
      Ok(value) => value
    }
    let out_path = match options.out_path {
      Some(path) => path
      None => "facet.lock.json"
    }
    @fs.write_text(out_path, @audit.encode_topic_lock(lock)) catch {
      error => {
        println("cannot write " + out_path + ": " + error.to_string())
        @env.exit(2)
        return
      }
    }
    println(
      "wrote " +
      out_path +
      " (" +
      lock.topics().length().to_string() +
      " topics, lockfileVersion=" +
      lock.lockfile_version().to_string() +
      ", hashAlgorithmVersion=" +
      lock.hash_algorithm_version() +
      ")",
    )
    return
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
    let baseline_input = match read_baseline(options) {
      Err(e) => {
        println(e)
        @env.exit(2)
        return
      }
      Ok(value) => value
    }
    let baseline = match baseline_input {
      AcceptedIds(ids) => ids
      LockBaseline(_) => {
        println("lockfile baseline is only supported for two-input comparisons")
        @env.exit(2)
        return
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
        ctx~,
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
        ctx~,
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
    let baseline_input = match read_baseline(options) {
      Err(e) => {
        println(e)
        @env.exit(2)
        return
      }
      Ok(value) => value
    }
    let baseline = match baseline_input {
      AcceptedIds(ids) => ids
      LockBaseline(_) => {
        println("lockfile baseline is only supported for two-input comparisons")
        @env.exit(2)
        return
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
        ctx~,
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
  let baseline_input = match read_baseline(options) {
    Err(e) => {
      println(e)
      @env.exit(2)
      return
    }
    Ok(value) => value
  }
  match options.mode {
    HelpSnapshot => {
      let result = match baseline_input {
        AcceptedIds(ids) =>
          output_for_snapshot(
            options.source,
            source,
            options.target,
            target,
            options.format,
            baseline=ids,
          )
        LockBaseline(lock) =>
          output_for_snapshot(
            options.source,
            source,
            options.target,
            target,
            options.format,
            lock=Some(lock),
          )
      }
      match result {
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
  let result = match baseline_input {
    AcceptedIds(ids) =>
      output_for(
        options.source,
        source,
        options.target,
        target,
        options.mode,
        options.format,
        baseline=ids,
        ctx~,
      )
    LockBaseline(lock) =>
      output_for(
        options.source,
        source,
        options.target,
        target,
        options.mode,
        options.format,
        ctx~,
        lock=Some(lock),
      )
  }
  match result {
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
    Rst => false
    Adoc => false
    Inventory => false
    HelpSnapshot => false
  }
}

///|
fn is_rst(mode : InputMode) -> Bool {
  match mode {
    Rst => true
    Markdown => false
    Adoc => false
    Inventory => false
    HelpSnapshot => false
  }
}

///|
fn is_adoc(mode : InputMode) -> Bool {
  match mode {
    Adoc => true
    Markdown => false
    Rst => false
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

///|
/// Parsing context for one CLI run: the documents loaded from `--ref-dir` (if
/// given) and the requested specification depth.
struct SpecContext {
  refs : Map[String, @json.Json]?
  depth : @audit.SpecDepth
  doc_format : DocFormat?
}

///|
fn empty_spec_context() -> SpecContext {
  { refs: None, depth: @audit.SpecDepth::Operations, doc_format: None, }
}

///|
/// Loader handed to the specification adapters.
///
/// Without `--ref-dir` every relative reference fails closed with the historical
/// single-file message. With it, only documents actually loaded from that
/// directory resolve; a reference that escapes the directory (for example
/// `../outside.json`) is reported as `ref-missing` instead of being widened
/// silently.
fn spec_loader(ctx : SpecContext) -> @audit.DocLoader {
  match ctx.refs {
    None => @audit.no_external_files()
    Some(docs) =>
      fn(key : String) -> Result[@json.Json, String] {
        match docs.get(key) {
          Some(node) => Ok(node)
          None =>
            Err(
              "reference file \"" +
              key +
              "\" is not inside the reference directory (see --ref-dir)",
            )
        }
      }
  }
}

///|
/// Read every JSON / YAML document under `dir` into memory up front, keyed by
/// the same joined path the `$ref` resolver computes (`dir/sub/file.json`).
///
/// The loader contract is synchronous while file IO is not, so the directory is
/// loaded once instead of being read lazily. The cost is bounded and stated in
/// the help text: all documents are parsed, and more than 4096 documents is
/// refused rather than silently truncated.
async fn load_ref_dir(dir : String) -> Result[Map[String, @json.Json], String] {
  let root = forward_slashes(trim_trailing_slashes(dir))
  if root == "" {
    return Err("--ref-dir must name a directory")
  }
  let out : Map[String, @json.Json] = Map([])
  let pending : Array[String] = [root]
  let mut files = 0
  while pending.length() > 0 {
    let current = match pending.pop() {
      Some(value) => value
      None => break
    }
    let entries = @fs.readdir(current, sort=true) catch {
      e =>
        return Err(
          "cannot read reference directory " + current + ": " + e.to_string(),
        )
    }
    for name in entries {
      let path = current + "/" + name
      let kind = @fs.kind(path) catch { _ => continue }
      if kind is Directory {
        pending.push(path)
        continue
      }
      let lower = name.to_lower()
      let is_json = lower.has_suffix(".json")
      let is_yaml = lower.has_suffix(".yaml") || lower.has_suffix(".yml")
      if !is_json && !is_yaml {
        continue
      }
      files += 1
      if files > 4096 {
        return Err(
          "reference directory holds more than 4096 documents; pass a narrower --ref-dir",
        )
      }
      let text = @fs.read_text(path) catch {
        e => return Err("cannot read " + path + ": " + e.to_string())
      }
      let node = if is_json {
        @json.parse(text) catch {
          e => return Err("invalid JSON in " + path + ": " + e.to_string())
        }
      } else {
        match @audit.parse_yaml(text) {
          Err(e) => return Err("invalid YAML in " + path + ": " + e)
          Ok(value) => value
        }
      }
      out.set(forward_slashes(path), node)
    }
  }
  Ok(out)
}

///|
/// The `$ref` resolver always joins path segments with `/`, so directory keys
/// must be normalized the same way: on Windows a walked path arrives with
/// backslashes, and a lookup keyed by those would never match.
fn forward_slashes(path : String) -> String {
  let mut out = ""
  let mut previous_slash = false
  for c in path {
    if c == '\\' || c == '/' {
      if !previous_slash {
        out = out + "/"
      }
      previous_slash = true
    } else {
      out = out + c.to_string()
      previous_slash = false
    }
  }
  out
}

///|
fn trim_trailing_slashes(dir : String) -> String {
  let mut end = dir.length()
  while end > 0 {
    let c = dir[end - 1]
    if c == '/' || c == '\\' {
      end -= 1
    } else {
      break
    }
  }
  if end == 1 && (dir[0] == '/' || dir[0] == '\\') {
    return dir[:end].to_owned()
  }
  dir[:end].to_owned()
}

///|
test "reference directory keys match the resolver's joined paths" {
  assert_eq(trim_trailing_slashes("examples/specs/"), "examples/specs")
  assert_eq(trim_trailing_slashes("examples/specs"), "examples/specs")
  assert_eq(trim_trailing_slashes("examples/specs\\\\"), "examples/specs")
  assert_eq(
    forward_slashes("E:\\repo\\examples\\specs"),
    "E:/repo/examples/specs",
  )
  assert_eq(forward_slashes("examples/specs"), "examples/specs")
  assert_eq(forward_slashes("examples//specs"), "examples/specs")
} ///|
/// `--ref-dir` plus `--spec-depth schema`: a specification split across files
/// resolves its relative references, and a contract-level removal (a query
/// parameter, a response field) is reported as a missing capability id — while
/// the operation-level view of the same pair stays clean, because no operation
/// disappeared.

///|
async test "reference directory and schema depth report parameter-level removals" {
  let dir = "examples/specs"
  let refs = match load_ref_dir(dir) {
    Err(e) => fail("reference directory must load: " + e)
    Ok(value) => value
  }
  assert_true(refs.length() >= 2)
  let read = async fn(name : String) -> String {
    let path = dir + "/" + name
    @fs.read_text(path) catch {
      _ => fail("missing fixture: " + path)
    }
  }
  let v4 = read("fleet-api.json")
  let v5 = read("fleet-api-v0.5.json")
  let deep : SpecContext = {
    refs: Some(refs),
    depth: @audit.SpecDepth::Schema,
    doc_format: None,
  }
  let (deep_code, deep_out) = output_for(
    dir + "/fleet-api.json",
    v4,
    dir + "/fleet-api-v0.5.json",
    v5,
    Inventory,
    Text,
    ctx=deep,
  ).unwrap()
  assert_eq(deep_code, 1)
  assert_true(deep_out.contains("missing topic get-backups.param.state"))
  assert_true(
    deep_out.contains(
      "missing topic get-backups-param-backup-id.response.200.bytes",
    ),
  )
  // Reworded summaries and unchanged structure must not be reported.
  assert_false(deep_out.contains("orphan topic"))
  let shallow : SpecContext = {
    refs: Some(refs),
    depth: @audit.SpecDepth::Operations,
    doc_format: None,
  }
  let (shallow_code, _) = output_for(
    dir + "/fleet-api.json",
    v4,
    dir + "/fleet-api-v0.5.json",
    v5,
    Inventory,
    Text,
    ctx=shallow,
  ).unwrap()
  assert_eq(shallow_code, 0)
}

///|
/// Without a reference directory, entering the schema view fails closed on the
/// relative `$ref` instead of reading the spec as a smaller capability list. The
/// operation-level view stays lazy: it never needs a parameter node, so it does
/// not touch the reference and does not fail — that difference is pinned here
/// instead of being hidden.
async test "relative specification refs fail closed once they are read" {
  let path = "examples/specs/fleet-api.json"
  let text = @fs.read_text(path) catch { _ => fail("missing fixture: " + path) }
  let deep : SpecContext = {
    refs: None,
    depth: @audit.SpecDepth::Schema,
    doc_format: None,
  }
  match output_for(path, text, path, text, Inventory, Text, ctx=deep) {
    Ok(_) => fail("a relative $ref must not resolve without --ref-dir")
    Err(message) =>
      assert_true(
        message.contains("ref-missing") ||
        message.contains("reference directory"),
      )
  }
  let (shallow_code, _) = output_for(path, text, path, text, Inventory, Text).unwrap()
  assert_eq(shallow_code, 0)
}

///|
test "specification flags are validated while parsing arguments" {
  assert_true(
    parse_args(["moon-facet", "inventory", "a.json", "b.json", "--ref-dir"])
    is Err(_),
  )
  assert_true(
    parse_args([
      "moon-facet", "inventory", "a.json", "b.json", "--ref-dir", "x", "--ref-dir",
      "y",
    ])
    is Err(_),
  )
  assert_true(
    parse_args([
      "moon-facet", "inventory", "a.json", "b.json", "--spec-depth", "deep",
    ])
    is Err(_),
  )
  let parsed = parse_args([
    "moon-facet", "inventory", "a.json", "b.json", "--spec-depth", "schema", "--ref-dir",
    "examples/specs",
  ]).unwrap()
  assert_eq(parsed.ref_dir, Some("examples/specs"))
  assert_true(parsed.depth is @audit.SpecDepth::Schema)
  let plain = parse_args(["moon-facet", "inventory", "a.json", "b.json"]).unwrap()
  assert_true(plain.depth is @audit.SpecDepth::Operations)
  assert_eq(plain.ref_dir, None)
}

///|
test "CLI --format selects reStructuredText and explicit override wins" {
  let auto_rst = parse_args(["moon-facet", "a.rst", "b.rst"]).unwrap()
  assert_true(is_rst(auto_rst.mode))
  let override_md = parse_args([
    "moon-facet", "a.rst", "b.rst", "--format", "markdown",
  ]).unwrap()
  assert_true(is_markdown(override_md.mode))
  let forced_rst = parse_args([
    "moon-facet", "markdown", "a.doc", "b.doc", "--format", "rst",
  ]).unwrap()
  assert_true(is_rst(forced_rst.mode))
  let md_default = parse_args(["moon-facet", "markdown", "a.md", "b.md"]).unwrap()
  assert_true(is_markdown(md_default.mode))
  assert_true(
    parse_args(["moon-facet", "a.rst", "b.rst", "--format", "asciidoc"])
    is Err(_),
  )
  assert_true(
    parse_args([
      "moon-facet", "a.rst", "b.rst", "--format", "rst", "--format", "md",
    ])
    is Err(_),
  )
  assert_true(
    parse_args(["moon-facet", "a.rst", "b.rst", "--format"]) is Err(_),
  )
}

///|
test "CLI compares reStructuredText and inventory extension override works" {
  let clean = output_for(
    "a.rst",
    "A {#a}\n=======\n",
    "b.rst",
    "重命名 {#a}\n=========\n",
    Rst,
    Text,
  ).unwrap()
  assert_eq(clean.0, 0)
  assert_true(clean.1.contains("1/1 topics covered"))
  let gap = output_for(
    "a.rst",
    "A {#a}\n=======\nB {#b}\n=======\n",
    "b.rst",
    "A {#a}\n=======\n",
    Rst,
    Json,
  ).unwrap()
  assert_eq(gap.0, 1)
  assert_true(gap.1.contains("\"kind\":\"missing\""))
  assert_true(
    output_for(
      "a.rst",
      "A {#has space}\n====================\n",
      "b.rst",
      "A {#a}\n=======\n",
      Rst,
      Text,
    )
    is Err(_),
  )
  let auto_clean = output_for(
    "required.rst",
    "Title {#rst-id}\n=================\n",
    "actual.rst",
    "Other title {#rst-id}\n=======================\n",
    Inventory,
    Text,
  ).unwrap()
  assert_eq(auto_clean.0, 0)
  assert_true(auto_clean.1.contains("1/1 topics covered"))
  let md_ctx : SpecContext = {
    refs: None,
    depth: @audit.SpecDepth::Operations,
    doc_format: Some(MarkdownDoc),
  }
  let md_clean = output_for(
    "required.rst",
    "# Markdown title {#md-id}\n",
    "actual.rst",
    "# Other Markdown title {#md-id}\n",
    Inventory,
    Text,
    ctx=md_ctx,
  ).unwrap()
  assert_eq(md_clean.0, 0)
  assert_true(md_clean.1.contains("1/1 topics covered"))
  let rst_ctx : SpecContext = {
    refs: None,
    depth: @audit.SpecDepth::Operations,
    doc_format: Some(RstDoc),
  }
  let forced_clean = output_for(
    "required.md",
    "Title {#forced}\n================\n",
    "actual.md",
    "Other {#forced}\n===============\n",
    Inventory,
    Text,
    ctx=rst_ctx,
  ).unwrap()
  assert_eq(forced_clean.0, 0)
  assert_true(forced_clean.1.contains("1/1 topics covered"))
}

///|
test "CLI inventory exposes RST version directives in text and JSON" {
  let manual =
    #|.. versionadded:: 1.2 Initial
    #|
    #|Backup {#backup}
    #|=================
  let json = output_for(
    "required.tsv",
    "backup\tBackup\n",
    "manual.rst",
    manual,
    Inventory,
    Json,
  ).unwrap()
  assert_eq(json.0, 0)
  assert_true(json.1.contains("\"since\":\"1.2\""))
  let text = output_for(
    "required.tsv",
    "backup\tBackup\n",
    "manual.rst",
    manual,
    Inventory,
    Text,
  ).unwrap()
  assert_eq(text.0, 0)
  assert_true(text.1.contains("since=1.2"))
}

///|
test "CLI --format selects AsciiDoc and overrides Markdown/RST extensions" {
  let auto = parse_args(["moon-facet", "a.adoc", "b.adoc"]).unwrap()
  assert_true(is_adoc(auto.mode))
  let forced = parse_args(["moon-facet", "a.md", "b.md", "--format", "adoc"]).unwrap()
  assert_true(is_adoc(forced.mode))
  let override_markdown = parse_args([
    "moon-facet", "a.adoc", "b.adoc", "--format", "markdown",
  ]).unwrap()
  assert_true(is_markdown(override_markdown.mode))
  let override_rst = parse_args([
    "moon-facet", "a.adoc", "b.adoc", "--format", "rst",
  ]).unwrap()
  assert_true(is_rst(override_rst.mode))
  let markdown_sub = parse_args([
    "moon-facet", "markdown", "a.adoc", "b.adoc", "--format", "adoc",
  ]).unwrap()
  assert_true(is_adoc(markdown_sub.mode))
  let clean = output_for(
    "a.adoc",
    "= A {#a}\n",
    "b.adoc",
    "== A {#a}\nbody\n",
    Adoc,
    Text,
  ).unwrap()
  assert_eq(clean.0, 0)
  assert_true(clean.1.contains("1/1 topics covered"))
  let gap = output_for(
    "a.adoc",
    "= A {#a}\n= B {#b}\n",
    "b.adoc",
    "= A {#a}\n",
    Adoc,
    Json,
  ).unwrap()
  assert_eq(gap.0, 1)
  assert_true(gap.1.contains("\"kind\":\"missing\""))
  let inventory = output_for(
    "required.tsv",
    "a\tA\n",
    "manual.adoc",
    "= Manual\n\n== A {#a}\n",
    Inventory,
    Text,
  ).unwrap()
  assert_eq(inventory.0, 0)
  assert_true(inventory.1.contains("1/1 topics covered"))
  let collection = output_for_collection(
    "required.tsv",
    "a\tA\n",
    ["manual.adoc"],
    ["= Manual\n\n== A {#a}\n"],
    Text,
  ).unwrap()
  assert_eq(collection.0, 0)
  assert_true(collection.1.contains("1/1 covered in all"))
}

///|
test "CLI lock subcommand normalizes source and validates options" {
  let options = parse_args(["moon-facet", "lock", "required.topics.tsv"]).unwrap()
  assert_true(options.lock)
  assert_eq(options.source, "required.topics.tsv")
  assert_true(options.mode is Inventory)
  assert_true(options.out_path is None)
  let written = parse_args([
    "moon-facet", "lock", "required.topics.tsv", "--out", "facet.lock.json",
  ]).unwrap()
  match written.out_path {
    Some(path) => assert_eq(path, "facet.lock.json")
    None => fail("expected --out to be recorded")
  }
  assert_true(parse_args(["moon-facet", "lock", "a.tsv", "b.tsv"]) is Err(_))
  assert_true(parse_args(["moon-facet", "lock", "a.tsv", "--json"]) is Err(_))
  assert_true(parse_args(["moon-facet", "lock", "a.tsv", "--out"]) is Err(_))
  assert_true(
    parse_args(["moon-facet", "markdown", "a.md", "b.md", "--out", "x"])
    is Err(_),
  )
}

///|
test "CLI --baseline lockfile reports missing, added and drift with distinct exit codes" {
  let source_text = "alpha\tAlpha\nbeta\tBeta\n"
  let source_topics = [
    @audit.TopicSpec::new("alpha", "Alpha").unwrap(),
    @audit.TopicSpec::new("beta", "Beta").unwrap(),
  ]
  let lock = @audit.build_topic_lock("required.tsv", source_text, source_topics).unwrap()
  let encoded = @audit.encode_topic_lock(lock)
  // Lockfile baselines are detected by name and by JSON content.
  let from_name = parse_baseline_input("facet.lock.json", encoded).unwrap()
  assert_true(from_name is LockBaseline(_))
  let from_text = parse_baseline_input("accepted.txt", "alpha\n").unwrap()
  assert_true(from_text is AcceptedIds(_))
  assert_true(parse_baseline_input("bad.lock.json", "{") is Err(_))
  // Added target topic: listed, exit 0.
  let added = output_for(
    "required.tsv",
    source_text,
    "target.tsv",
    "alpha\tAlpha\nbeta\tBeta\ngamma\tGamma\n",
    Inventory,
    Text,
    lock=Some(lock),
  ).unwrap()
  assert_eq(added.0, 0)
  assert_true(added.1.contains("added (1):"))
  assert_true(added.1.contains("- gamma"))
  // Missing target topic: exit 1.
  let missing = output_for(
    "required.tsv",
    source_text,
    "target.tsv",
    "alpha\tAlpha\n",
    Inventory,
    Json,
    lock=Some(lock),
  ).unwrap()
  assert_eq(missing.0, 1)
  assert_true(missing.1.contains("\"missing\":[\"beta\"]"))
  // Same ids with a renamed source manifest: baseline drift, exit 3.
  let drift = output_for(
    "renamed.tsv",
    source_text,
    "target.tsv",
    source_text,
    Inventory,
    Text,
    lock=Some(lock),
  ).unwrap()
  assert_eq(drift.0, 3)
  assert_true(drift.1.contains("baseline-drift (2):"))
  assert_true(drift.1.contains("source \"required.tsv\" -> \"renamed.tsv\""))
}
