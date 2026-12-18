///|
/// A stable topic occurrence extracted from a Markdown heading such as
/// `## Authentication {#auth}`.
pub struct TopicOccurrence {
  document : String
  topic_id : String
  title : String
  level : Int32
  since : String?
  changed : String?
  deprecated : String?
}

///|
/// Format-independent topic supplied by an adapter or application.
pub struct TopicSpec {
  topic_id : String
  title : String
  since : String?
  changed : String?
  deprecated : String?
}

///|
pub fn TopicSpec::new(
  topic_id : String,
  title : String,
  since~ : String = "",
  changed~ : String = "",
  deprecated~ : String = "",
) -> Result[TopicSpec, String] {
  let id = topic_id.trim().to_owned()
  let label = title.trim().to_owned()
  if id == "" || label == "" {
    return Err("topic id and title must not be empty")
  }
  for c in id {
    if !is_id_char(c) {
      return Err("invalid topic id: " + id)
    }
  }
  let since_value = since.trim().to_owned()
  let changed_value = changed.trim().to_owned()
  let deprecated_value = deprecated.trim().to_owned()
  Ok({
    topic_id: id,
    title: label,
    since: if since_value == "" {
      None
    } else {
      Some(since_value)
    },
    changed: if changed_value == "" {
      None
    } else {
      Some(changed_value)
    },
    deprecated: if deprecated_value == "" {
      None
    } else {
      Some(deprecated_value)
    },
  })
}

///|
/// Parse `topic-id<TAB>human title` lines. Empty lines and `#` comments are
/// ignored; malformed records fail closed for CI use.
pub fn parse_inventory_manifest(
  text : String,
) -> Result[Array[TopicSpec], String] {
  let out : Array[TopicSpec] = []
  let mut line_number = 0
  for raw in text.split("\n") {
    line_number += 1
    let line = raw.trim().to_owned()
    if line == "" || line.has_prefix("#") {
      continue
    }
    let fields : Array[String] = []
    for field in line.split("\t") {
      fields.push(field.trim().to_owned())
    }
    if fields.length() < 2 || fields.length() > 5 {
      return Err(
        "inventory line " +
        line_number.to_string() +
        " must contain 2 to 5 tab-separated fields",
      )
    }
    let topic_id = fields[0]
    let title = fields[1]
    if topic_id == "" || title == "" {
      return Err(
        "inventory line " + line_number.to_string() + " has an empty field",
      )
    }
    for c in topic_id {
      if !is_id_char(c) {
        return Err(
          "inventory line " +
          line_number.to_string() +
          " has an invalid topic id",
        )
      }
    }
    let since = if fields.length() > 2 { fields[2] } else { "" }
    let changed = if fields.length() > 3 { fields[3] } else { "" }
    let deprecated = if fields.length() > 4 { fields[4] } else { "" }
    out.push(
      TopicSpec::new(topic_id, title, since~, changed~, deprecated~).unwrap(),
    )
  }
  Ok(out)
}

///|
pub fn TopicOccurrence::document(self : TopicOccurrence) -> String {
  self.document
}

///|
pub fn TopicOccurrence::topic_id(self : TopicOccurrence) -> String {
  self.topic_id
}

///|
pub fn TopicOccurrence::title(self : TopicOccurrence) -> String {
  self.title
}

///|
pub fn TopicOccurrence::level(self : TopicOccurrence) -> Int32 {
  self.level
}

///|
pub fn TopicOccurrence::since(self : TopicOccurrence) -> String? {
  self.since
}

///|
pub fn TopicOccurrence::changed(self : TopicOccurrence) -> String? {
  self.changed
}

///|
pub fn TopicOccurrence::deprecated(self : TopicOccurrence) -> String? {
  self.deprecated
}

///|
pub fn TopicSpec::since(self : TopicSpec) -> String? {
  self.since
}

///|
pub fn TopicSpec::changed(self : TopicSpec) -> String? {
  self.changed
}

///|
pub fn TopicSpec::deprecated(self : TopicSpec) -> String? {
  self.deprecated
}

///|
/// Parse only explicitly annotated headings. Plain headings remain available to
/// the outline parser but do not accidentally become cross-document identities.
pub fn extract_topics(
  document : String,
  markdown : String,
) -> Array[TopicOccurrence] {
  let out : Array[TopicOccurrence] = []
  for section in @parse.parse_sections(markdown) {
    match split_topic_annotation(section.title()) {
      Some((title, topic_id)) =>
        out.push({
          document,
          topic_id,
          title,
          level: section.level(),
          since: None,
          changed: None,
          deprecated: None,
        })
      None => ()
    }
  }
  out
}

///|
/// Strict extraction for CI: an apparent marker must be valid instead of
/// being silently treated as an ordinary heading.
pub fn extract_topics_checked(
  document : String,
  markdown : String,
) -> Result[Array[TopicOccurrence], String] {
  let out : Array[TopicOccurrence] = []
  for section in @parse.parse_sections(markdown) {
    match split_topic_annotation(section.title()) {
      Some((title, topic_id)) =>
        out.push({
          document,
          topic_id,
          title,
          level: section.level(),
          since: None,
          changed: None,
          deprecated: None,
        })
      None =>
        if section.title().contains("{#") {
          return Err(
            "invalid topic annotation in " + document + ": " + section.title(),
          )
        }
    }
  }
  Ok(out)
}

///|
/// Audit issue. The source document defines the required topic set.
pub enum AuditIssue {
  Missing(String, String)
  Duplicate(String, String, Int32)
  Orphan(String, String)
}

///|
pub fn AuditIssue::describe(self : AuditIssue) -> String {
  match self {
    Missing(id, title) => "missing topic " + id + " (" + title + ")"
    Duplicate(id, document, count) =>
      "duplicate topic " +
      id +
      " in " +
      document +
      " (" +
      count.to_string() +
      ")"
    Orphan(id, title) => "orphan topic " + id + " (" + title + ")"
  }
}

///|
pub fn AuditIssue::topic_id(self : AuditIssue) -> String {
  match self {
    Missing(id, _) => id
    Duplicate(id, _, _) => id
    Orphan(id, _) => id
  }
}

///|
/// Stable machine-readable issue category used by JSON and SARIF reports.
pub fn AuditIssue::kind(self : AuditIssue) -> String {
  match self {
    Missing(_, _) => "missing"
    Duplicate(_, _, _) => "duplicate"
    Orphan(_, _) => "orphan"
  }
}

///|
/// Document a location marker points at: the required document for a
/// missing topic, the owning document for a duplicate, and the target
/// document for an orphan.
fn issue_document(
  issue : AuditIssue,
  source : String,
  target : String,
) -> String {
  match issue {
    Missing(_, _) => source
    Duplicate(_, document, _) => document
    Orphan(_, _) => target
  }
}

///|
fn issue_rank(issue : AuditIssue) -> Int32 {
  match issue {
    Missing(_, _) => 0
    Duplicate(_, _, _) => 1
    Orphan(_, _) => 2
  }
}

///|
fn issue_group(issue : AuditIssue) -> String {
  match issue {
    Missing(_, title) => title
    Duplicate(_, document, _) => document
    Orphan(_, title) => title
  }
}

///|
fn str_less(a : String, b : String) -> Bool {
  let ca = chars_of(a)
  let cb = chars_of(b)
  let n = if ca.length() < cb.length() { ca.length() } else { cb.length() }
  let mut i = 0
  while i < n {
    if ca[i] != cb[i] {
      return ca[i] < cb[i]
    }
    i += 1
  }
  ca.length() < cb.length()
}

///|
fn issue_less(a : AuditIssue, b : AuditIssue) -> Bool {
  let ra = issue_rank(a)
  let rb = issue_rank(b)
  if ra != rb {
    return ra < rb
  }
  if a.topic_id() != b.topic_id() {
    return str_less(a.topic_id(), b.topic_id())
  }
  str_less(issue_group(a), issue_group(b))
}

///|
/// Deterministic issue order: category rank, topic id, then owning group.
/// Reports must stay reproducible across runs and backends.
fn sorted_issues(issues : Array[AuditIssue]) -> Array[AuditIssue] {
  let mut remaining = issues.copy()
  let out : Array[AuditIssue] = []
  while remaining.length() > 0 {
    let mut best = 0
    let mut i = 1
    while i < remaining.length() {
      if issue_less(remaining[i], remaining[best]) {
        best = i
      }
      i += 1
    }
    out.push(remaining[best])
    let next : Array[AuditIssue] = []
    for j in 0..<remaining.length() {
      if j != best {
        next.push(remaining[j])
      }
    }
    remaining = next
  }
  out
}

///|
pub struct CoverageReport {
  source_document : String
  target_document : String
  required : Int32
  covered : Int32
  issues : Array[AuditIssue]
  versioned_topics : Array[TopicOccurrence]
}

///|
pub fn CoverageReport::required(self : CoverageReport) -> Int32 {
  self.required
}

///|
pub fn CoverageReport::covered(self : CoverageReport) -> Int32 {
  self.covered
}

///|
pub fn CoverageReport::issues(self : CoverageReport) -> Array[AuditIssue] {
  self.issues.copy()
}

///|
pub fn CoverageReport::is_clean(self : CoverageReport) -> Bool {
  self.issues.is_empty()
}

///|
/// Optional version metadata carried by topics in this comparison; empty when
/// neither side declared any `since`/`changed`/`deprecated` annotation.
pub fn CoverageReport::versioned_topics(
  self : CoverageReport,
) -> Array[TopicOccurrence] {
  self.versioned_topics.copy()
}

///|
/// Apply an explicit baseline of accepted topic ids. Suppression happens after
/// the complete report is built, so the unsuppressed report remains auditable.
pub fn CoverageReport::suppress(
  self : CoverageReport,
  accepted_topic_ids : Array[String],
) -> CoverageReport {
  let kept : Array[AuditIssue] = []
  for issue in self.issues {
    let mut accepted = false
    for id in accepted_topic_ids {
      if id == issue.topic_id() {
        accepted = true
      }
    }
    if !accepted {
      kept.push(issue)
    }
  }
  {
    source_document: self.source_document,
    target_document: self.target_document,
    required: self.required,
    covered: self.covered,
    issues: kept,
    versioned_topics: self.versioned_topics,
  }
}

///|
pub struct BaselineResult {
  report : CoverageReport
  unused_topic_ids : Array[String]
}

///|
pub fn BaselineResult::report(self : BaselineResult) -> CoverageReport {
  self.report
}

///|
pub fn BaselineResult::unused_topic_ids(self : BaselineResult) -> Array[String] {
  self.unused_topic_ids.copy()
}

///|
/// Apply a baseline and report entries that no longer match an issue. Stale
/// suppressions are evidence that the baseline should be cleaned up.
pub fn CoverageReport::apply_baseline(
  self : CoverageReport,
  accepted_topic_ids : Array[String],
) -> BaselineResult {
  let unused : Array[String] = []
  for id in accepted_topic_ids {
    let mut found = false
    for issue in self.issues {
      if issue.topic_id() == id {
        found = true
      }
    }
    if !found && !contains_string(unused, id) {
      unused.push(id)
    }
  }
  { report: self.suppress(accepted_topic_ids), unused_topic_ids: unused, }
}

///|
/// Compare two documents by stable topic id. Renames and moves are accepted;
/// missing, duplicate, and target-only topics are reported deterministically.
pub fn compare(
  source_document : String,
  source_markdown : String,
  target_document : String,
  target_markdown : String,
) -> CoverageReport {
  let source = extract_topics(source_document, source_markdown)
  let target = extract_topics(target_document, target_markdown)
  compare_occurrences(source_document, source, target_document, target)
}

///|
/// Compare inventories produced by any parser or data source. JSON schemas,
/// API capability matrices, or other formats do not need to become Markdown.
pub fn compare_inventory(
  source_document : String,
  source_topics : Array[TopicSpec],
  target_document : String,
  target_topics : Array[TopicSpec],
) -> CoverageReport {
  let source : Array[TopicOccurrence] = source_topics.map(fn(item) {
    {
      document: source_document,
      topic_id: item.topic_id,
      title: item.title,
      level: 0,
      since: item.since,
      changed: item.changed,
      deprecated: item.deprecated,
    }
  })
  let target : Array[TopicOccurrence] = target_topics.map(fn(item) {
    {
      document: target_document,
      topic_id: item.topic_id,
      title: item.title,
      level: 0,
      since: item.since,
      changed: item.changed,
      deprecated: item.deprecated,
    }
  })
  compare_occurrences(source_document, source, target_document, target)
}

///|
/// Fail-closed comparison for inventories supplied by adapters or applications.
pub fn compare_inventory_checked(
  source_document : String,
  source_topics : Array[TopicSpec],
  target_document : String,
  target_topics : Array[TopicSpec],
) -> Result[CoverageReport, String] {
  if source_topics.is_empty() {
    return Err("source inventory must contain at least one topic")
  }
  let validate = fn(
    label : String,
    topics : Array[TopicSpec],
  ) -> Result[Unit, String] {
    for index, item in topics {
      match TopicSpec::new(item.topic_id, item.title) {
        Err(e) => return Err(label + " item " + index.to_string() + ": " + e)
        Ok(_) => ()
      }
    }
    Ok(())
  }
  match validate("source", source_topics) {
    Err(e) => return Err(e)
    Ok(_) => ()
  }
  match validate("target", target_topics) {
    Err(e) => return Err(e)
    Ok(_) => ()
  }
  Ok(
    compare_inventory(
      source_document, source_topics, target_document, target_topics,
    ),
  )
}

///|
fn compare_occurrences(
  source_document : String,
  source : Array[TopicOccurrence],
  target_document : String,
  target : Array[TopicOccurrence],
) -> CoverageReport {
  let issues : Array[AuditIssue] = []
  let mut covered = 0
  for source_index in 0..<source.length() {
    let item = source[source_index]
    let source_count = count_id(source, item.topic_id())
    if source_count > 1 && first_index(source, item.topic_id()) == source_index {
      issues.push(Duplicate(item.topic_id(), source_document, source_count))
    }
    let target_count = count_id(target, item.topic_id())
    if target_count == 0 {
      if first_index(source, item.topic_id()) == source_index {
        issues.push(Missing(item.topic_id(), item.title()))
      }
    } else if first_index(source, item.topic_id()) == source_index {
      covered += 1
    }
  }
  for target_index in 0..<target.length() {
    let item = target[target_index]
    let target_count = count_id(target, item.topic_id())
    if target_count > 1 && first_index(target, item.topic_id()) == target_index {
      issues.push(Duplicate(item.topic_id(), target_document, target_count))
    }
    if count_id(source, item.topic_id()) == 0 &&
      first_index(target, item.topic_id()) == target_index {
      issues.push(Orphan(item.topic_id(), item.title()))
    }
  }
  let versioned : Array[TopicOccurrence] = []
  for item in source {
    if has_version_info(item) {
      versioned.push(item)
    }
  }
  for item in target {
    if has_version_info(item) {
      versioned.push(item)
    }
  }
  {
    source_document,
    target_document,
    required: unique_count(source),
    covered,
    issues: sorted_issues(issues),
    versioned_topics: sorted_versioned_topics(versioned),
  }
}

///|
fn has_version_info(item : TopicOccurrence) -> Bool {
  match item.since {
    Some(_) => true
    None =>
      match item.changed {
        Some(_) => true
        None =>
          match item.deprecated {
            Some(_) => true
            None => false
          }
      }
  }
}

///|
fn topic_version_less(a : TopicOccurrence, b : TopicOccurrence) -> Bool {
  if a.document != b.document {
    str_less(a.document, b.document)
  } else if a.topic_id != b.topic_id {
    str_less(a.topic_id, b.topic_id)
  } else {
    str_less(a.title, b.title)
  }
}

///|
fn sorted_versioned_topics(
  topics : Array[TopicOccurrence],
) -> Array[TopicOccurrence] {
  let mut remaining = topics.copy()
  let out : Array[TopicOccurrence] = []
  while remaining.length() > 0 {
    let mut best = 0
    let mut i = 1
    while i < remaining.length() {
      if topic_version_less(remaining[i], remaining[best]) {
        best = i
      }
      i += 1
    }
    out.push(remaining[best])
    let next : Array[TopicOccurrence] = []
    for j in 0..<remaining.length() {
      if j != best {
        next.push(remaining[j])
      }
    }
    remaining = next
  }
  out
}

///|
/// Strict CI entry point. It rejects malformed annotations before comparison.
pub fn compare_checked(
  source_document : String,
  source_markdown : String,
  target_document : String,
  target_markdown : String,
) -> Result[CoverageReport, String] {
  match extract_topics_checked(source_document, source_markdown) {
    Err(e) => return Err(e)
    Ok(_) => ()
  }
  match extract_topics_checked(target_document, target_markdown) {
    Err(e) => return Err(e)
    Ok(_) => ()
  }
  Ok(
    compare(source_document, source_markdown, target_document, target_markdown),
  )
}

///|
pub fn CoverageReport::to_text(self : CoverageReport) -> String {
  let mut text = self.source_document +
    " -> " +
    self.target_document +
    ": " +
    self.covered.to_string() +
    "/" +
    self.required.to_string() +
    " topics covered\n"
  for issue in self.issues {
    text = text + "- " + issue.describe() + "\n"
  }
  for item in self.versioned_topics {
    let mut line = "+ version " + item.topic_id + " (" + item.document + ")"
    match item.since {
      Some(value) => line = line + " since=" + value
      None => ()
    }
    match item.changed {
      Some(value) => line = line + " changed=" + value
      None => ()
    }
    match item.deprecated {
      Some(value) => line = line + " deprecated=" + value
      None => ()
    }
    text = text + line + "\n"
  }
  text
}

///|
/// Stable machine-readable report for CI artifacts and downstream tooling.
pub fn CoverageReport::to_json(self : CoverageReport) -> String {
  let mut issues = "["
  for i in 0..<self.issues.length() {
    if i > 0 {
      issues = issues + ","
    }
    issues = issues +
      issue_json(self.issues[i], self.source_document, self.target_document)
  }
  issues = issues + "]"
  let mut versioned_json = ""
  if !self.versioned_topics.is_empty() {
    let mut items = "["
    for i in 0..<self.versioned_topics.length() {
      if i > 0 {
        items = items + ","
      }
      items = items + versioned_topic_json(self.versioned_topics[i])
    }
    items = items + "]"
    versioned_json = ",\"topics\":" + items
  }
  "{\"source\":\"" +
  json_escape(self.source_document) +
  "\",\"target\":\"" +
  json_escape(self.target_document) +
  "\",\"required\":" +
  self.required.to_string() +
  ",\"covered\":" +
  self.covered.to_string() +
  ",\"clean\":" +
  self.is_clean().to_string() +
  ",\"issues\":" +
  issues +
  versioned_json +
  "}"
}

///|
fn versioned_topic_json(item : TopicOccurrence) -> String {
  let mut out = "{\"document\":\"" +
    json_escape(item.document) +
    "\",\"topic_id\":\"" +
    json_escape(item.topic_id) +
    "\",\"title\":\"" +
    json_escape(item.title) +
    "\""
  match item.since {
    Some(value) => out = out + ",\"since\":\"" + json_escape(value) + "\""
    None => ()
  }
  match item.changed {
    Some(value) => out = out + ",\"changed\":\"" + json_escape(value) + "\""
    None => ()
  }
  match item.deprecated {
    Some(value) => out = out + ",\"deprecated\":\"" + json_escape(value) + "\""
    None => ()
  }
  out + "}"
}

///|
fn issue_json(issue : AuditIssue, source : String, target : String) -> String {
  let document = issue_document(issue, source, target)
  match issue {
    Missing(id, title) =>
      "{\"kind\":\"missing\",\"topic_id\":\"" +
      json_escape(id) +
      "\",\"document\":\"" +
      json_escape(document) +
      "\",\"title\":\"" +
      json_escape(title) +
      "\"}"
    Duplicate(id, _, count) =>
      "{\"kind\":\"duplicate\",\"topic_id\":\"" +
      json_escape(id) +
      "\",\"document\":\"" +
      json_escape(document) +
      "\",\"count\":" +
      count.to_string() +
      "}"
    Orphan(id, title) =>
      "{\"kind\":\"orphan\",\"topic_id\":\"" +
      json_escape(id) +
      "\",\"document\":\"" +
      json_escape(document) +
      "\",\"title\":\"" +
      json_escape(title) +
      "\"}"
  }
}

///|
/// SARIF 2.1.0 report for CI code-scanning dashboards. Each result carries a
/// rule id, a topic id, and an artifact location; results keep the same
/// deterministic order as the JSON report.
pub fn CoverageReport::to_sarif(self : CoverageReport) -> String {
  let mut results = "["
  for i in 0..<self.issues.length() {
    if i > 0 {
      results = results + ","
    }
    results = results +
      sarif_result(self.issues[i], self.source_document, self.target_document)
  }
  results = results + "]"
  "{\"$schema\":\"https://json.schemastore.org/sarif-2.1.0.json\"," +
  "\"version\":\"2.1.0\",\"runs\":[{\"tool\":{\"driver\":{" +
  "\"name\":\"moon-facet\",\"informationUri\":\"https://github.com/Duckweed-yhb/moon-facet\"," +
  "\"rules\":" +
  sarif_rules() +
  "}},\"results\":" +
  results +
  "}]}"
}

///|
fn sarif_rules() -> String {
  "[" +
  "{\"id\":\"missing\",\"shortDescription\":{\"text\":\"Required topic absent from the target document\"}}," +
  "{\"id\":\"duplicate\",\"shortDescription\":{\"text\":\"Topic id defined more than once in one document\"}}," +
  "{\"id\":\"orphan\",\"shortDescription\":{\"text\":\"Topic present in target but absent from the required inventory\"}}" +
  "]"
}

///|
fn sarif_result(issue : AuditIssue, source : String, target : String) -> String {
  let rule = issue.kind()
  let document = issue_document(issue, source, target)
  "{\"ruleId\":\"" +
  rule +
  "\",\"level\":\"warning\",\"message\":{\"text\":\"" +
  json_escape(issue.describe()) +
  "\"},\"locations\":[{\"physicalLocation\":{\"artifactLocation\":{\"uri\":\"" +
  json_escape(document) +
  "\"}}}],\"properties\":{\"topic_id\":\"" +
  json_escape(issue.topic_id()) +
  "\",\"kind\":\"" +
  rule +
  "\"}}"
}

///|
fn json_escape(text : String) -> String {
  let mut out = ""
  for c in text {
    let escaped = match c {
      '\"' => "\\\""
      '\\' => "\\\\"
      '\n' => "\\n"
      '\r' => "\\r"
      '\t' => "\\t"
      _ => c.to_string()
    }
    out = out + escaped
  }
  out
}

///|
fn split_topic_annotation(title : String) -> (String, String)? {
  let chars = chars_of(title)
  if chars.length() < 5 || chars[chars.length() - 1] != '}' {
    return None
  }
  let mut marker = -1
  let mut i = 0
  while i + 1 < chars.length() {
    if chars[i] == '{' && chars[i + 1] == '#' {
      marker = i
    }
    i += 1
  }
  if marker < 0 {
    return None
  }
  let mut topic_id = ""
  for j in (marker + 2)..<(chars.length() - 1) {
    let c = chars[j]
    if !is_id_char(c) {
      return None
    }
    topic_id = topic_id + c.to_string()
  }
  if topic_id == "" {
    return None
  }
  let mut title_end = marker
  while title_end > 0 &&
        (chars[title_end - 1] == ' ' || chars[title_end - 1] == '\t') {
    title_end -= 1
  }
  let mut plain = ""
  for j in 0..<title_end {
    plain = plain + chars[j].to_string()
  }
  if plain == "" {
    return None
  }
  Some((plain, topic_id))
}

///|
fn chars_of(text : String) -> Array[Char] {
  let out : Array[Char] = []
  for c in text {
    out.push(c)
  }
  out
}

///|
/// Characters an id may contain. `%` is included because path segments outside
/// this set are percent-encoded into ids (`@me` -> `%40me`); every other input
/// language keeps accepting exactly what it accepted before.
fn is_id_char(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') ||
  (c >= 'A' && c <= 'Z') ||
  (c >= '0' && c <= '9') ||
  c == '-' ||
  c == '_' ||
  c == '.' ||
  c == '%'
}

///|
fn count_id(items : Array[TopicOccurrence], id : String) -> Int32 {
  let mut count = 0
  for item in items {
    if item.topic_id() == id {
      count += 1
    }
  }
  count
}

///|
fn first_index(items : Array[TopicOccurrence], id : String) -> Int32 {
  for i in 0..<items.length() {
    if items[i].topic_id() == id {
      return i
    }
  }
  -1
}

///|
fn unique_count(items : Array[TopicOccurrence]) -> Int32 {
  let mut count = 0
  for i in 0..<items.length() {
    if first_index(items, items[i].topic_id()) == i {
      count += 1
    }
  }
  count
}

///|
fn contains_string(items : Array[String], wanted : String) -> Bool {
  for item in items {
    if item == wanted {
      return true
    }
  }
  false
}

///|

///|
/// Version fields attached to a heading by parsed version directives.
fn rst_heading_versions(
  scan : @parse.RstDirectiveScan,
  index : Int32,
) -> (String?, String?, String?) {
  for annotation in scan.annotations() {
    if annotation.heading_index() == index {
      return (annotation.since(), annotation.changed(), annotation.deprecated())
    }
  }
  (None, None, None)
}

///|
/// Extract annotated topics from reStructuredText. Headings use the same
/// `{#topic-id}` annotation normalization as Markdown; version directives are
/// attached to the following heading as optional `since`/`changed`/`deprecated`.
pub fn extract_topics_rst(
  document : String,
  rst : String,
) -> Array[TopicOccurrence] {
  let out : Array[TopicOccurrence] = []
  let scan = @parse.parse_rst_version_directives(rst)
  let sections = @parse.parse_rst_sections(rst)
  for index, section in sections {
    match split_topic_annotation(section.title()) {
      Some((title, topic_id)) => {
        let (since, changed, deprecated) = rst_heading_versions(scan, index)
        out.push({
          document,
          topic_id,
          title,
          level: section.level(),
          since,
          changed,
          deprecated,
        })
      }
      None => ()
    }
  }
  out
}

///|
/// Strict reStructuredText extraction: malformed annotations fail closed with
/// the same document context as Markdown.
pub fn extract_topics_rst_checked(
  document : String,
  rst : String,
) -> Result[Array[TopicOccurrence], String] {
  let out : Array[TopicOccurrence] = []
  let scan = @parse.parse_rst_version_directives(rst)
  let sections = @parse.parse_rst_sections(rst)
  for index, section in sections {
    match split_topic_annotation(section.title()) {
      Some((title, topic_id)) => {
        let (since, changed, deprecated) = rst_heading_versions(scan, index)
        out.push({
          document,
          topic_id,
          title,
          level: section.level(),
          since,
          changed,
          deprecated,
        })
      }
      None =>
        if section.title().contains("{#") {
          return Err(
            "invalid topic annotation in " + document + ": " + section.title(),
          )
        }
    }
  }
  Ok(out)
}

///|
/// Compare two reStructuredText documents by stable topic id, reusing the same
/// comparison kernel and annotation normalization as Markdown.
pub fn compare_rst(
  source_document : String,
  source_rst : String,
  target_document : String,
  target_rst : String,
) -> CoverageReport {
  let source = extract_topics_rst(source_document, source_rst)
  let target = extract_topics_rst(target_document, target_rst)
  compare_occurrences(source_document, source, target_document, target)
}

///|
/// Strict reStructuredText comparison: malformed annotations fail closed.
pub fn compare_rst_checked(
  source_document : String,
  source_rst : String,
  target_document : String,
  target_rst : String,
) -> Result[CoverageReport, String] {
  match extract_topics_rst_checked(source_document, source_rst) {
    Err(e) => return Err(e)
    Ok(_) => ()
  }
  match extract_topics_rst_checked(target_document, target_rst) {
    Err(e) => return Err(e)
    Ok(_) => ()
  }
  Ok(compare_rst(source_document, source_rst, target_document, target_rst))
}

///|
/// Extract annotated topics from AsciiDoc title/attribute subset. Headings use
/// the same `{#topic-id}` annotation normalization as Markdown and RST.
pub fn extract_topics_adoc(
  document : String,
  adoc : String,
) -> Array[TopicOccurrence] {
  let out : Array[TopicOccurrence] = []
  for section in @parse.parse_adoc_sections(adoc) {
    match split_topic_annotation(section.title()) {
      Some((title, topic_id)) =>
        out.push({
          document,
          topic_id,
          title,
          level: section.level(),
          since: None,
          changed: None,
          deprecated: None,
        })
      None => ()
    }
  }
  out
}

///|
/// Strict AsciiDoc extraction: malformed annotations fail closed with the
/// same document context as Markdown and RST.
pub fn extract_topics_adoc_checked(
  document : String,
  adoc : String,
) -> Result[Array[TopicOccurrence], String] {
  let out : Array[TopicOccurrence] = []
  for section in @parse.parse_adoc_sections(adoc) {
    match split_topic_annotation(section.title()) {
      Some((title, topic_id)) =>
        out.push({
          document,
          topic_id,
          title,
          level: section.level(),
          since: None,
          changed: None,
          deprecated: None,
        })
      None =>
        if section.title().contains("{#") {
          return Err(
            "invalid topic annotation in " + document + ": " + section.title(),
          )
        }
    }
  }
  Ok(out)
}

///|
/// Compare two AsciiDoc documents by stable topic id, reusing the same
/// comparison kernel and annotation normalization as Markdown and RST.
pub fn compare_adoc(
  source_document : String,
  source_adoc : String,
  target_document : String,
  target_adoc : String,
) -> CoverageReport {
  let source = extract_topics_adoc(source_document, source_adoc)
  let target = extract_topics_adoc(target_document, target_adoc)
  compare_occurrences(source_document, source, target_document, target)
}

///|
/// Strict AsciiDoc comparison: malformed annotations fail closed.
pub fn compare_adoc_checked(
  source_document : String,
  source_adoc : String,
  target_document : String,
  target_adoc : String,
) -> Result[CoverageReport, String] {
  match extract_topics_adoc_checked(source_document, source_adoc) {
    Err(e) => return Err(e)
    Ok(_) => ()
  }
  match extract_topics_adoc_checked(target_document, target_adoc) {
    Err(e) => return Err(e)
    Ok(_) => ()
  }
  Ok(compare_adoc(source_document, source_adoc, target_document, target_adoc))
}
