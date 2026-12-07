///|
/// One target document compared against the shared required inventory.
pub struct TargetReport {
  document : String
  report : CoverageReport
}

///|
pub fn TargetReport::document(self : TargetReport) -> String {
  self.document
}

///|
pub fn TargetReport::report(self : TargetReport) -> CoverageReport {
  self.report
}

///|
/// A collection audit: one required inventory compared against many target
/// documents (implementations, languages, releases, or manuals). All target
/// reports keep a deterministic document order, and every nested issue list
/// is already sorted by the core comparison model.
pub struct CollectionReport {
  required_document : String
  required_ids : Array[String]
  targets : Array[TargetReport]
}

///|
pub fn CollectionReport::required_document(self : CollectionReport) -> String {
  self.required_document
}

///|
pub fn CollectionReport::required(self : CollectionReport) -> Int32 {
  self.required_ids.length()
}

///|
pub fn CollectionReport::target_count(self : CollectionReport) -> Int32 {
  self.targets.length()
}

///|
pub fn CollectionReport::targets(
  self : CollectionReport,
) -> Array[TargetReport] {
  self.targets.copy()
}

///|
/// Required topics covered by every target document.
pub fn CollectionReport::covered_in_all(self : CollectionReport) -> Int32 {
  let mut count = 0
  for id in self.required_ids {
    let mut present_everywhere = true
    for target in self.targets {
      if is_missing(target.report().issues(), id) {
        present_everywhere = false
      }
    }
    if present_everywhere {
      count += 1
    }
  }
  count
}

///|
/// Required topics covered by at least one target document.
pub fn CollectionReport::covered_in_any(self : CollectionReport) -> Int32 {
  let mut count = 0
  for id in self.required_ids {
    let mut present_somewhere = false
    for target in self.targets {
      if !is_missing(target.report().issues(), id) {
        present_somewhere = true
      }
    }
    if present_somewhere {
      count += 1
    }
  }
  count
}

///|
pub fn CollectionReport::is_clean(self : CollectionReport) -> Bool {
  for target in self.targets {
    if !target.report().is_clean() {
      return false
    }
  }
  true
}

///|
/// Per-target issue groups, ordered by document name.
pub fn CollectionReport::issue_groups(
  self : CollectionReport,
) -> Array[(String, Array[AuditIssue])] {
  let out : Array[(String, Array[AuditIssue])] = []
  for target in self.targets {
    out.push((target.document(), target.report().issues()))
  }
  out
}

///|
/// Compare a required inventory against many target inventories. Format
/// agnostic: callers may feed Markdown-derived, TSV, JSON, or API lists.
pub fn compare_collection(
  required_document : String,
  required_topics : Array[TopicSpec],
  targets : Array[(String, Array[TopicSpec])],
) -> CollectionReport {
  let reports : Array[TargetReport] = []
  for (document, topics) in targets {
    let report = compare_inventory(
      required_document, required_topics, document, topics,
    )
    reports.push({ document, report, })
  }
  let sorted = sort_target_reports(reports)
  let required_ids = unique_required_ids(required_topics)
  { required_document, required_ids, targets: sorted, }
}

///|
/// Fail-closed collection entry point. Rejects an empty required inventory,
/// an empty target set, duplicated target names, and invalid specs before
/// any report is built.
pub fn compare_collection_checked(
  required_document : String,
  required_topics : Array[TopicSpec],
  targets : Array[(String, Array[TopicSpec])],
) -> Result[CollectionReport, String] {
  if required_topics.is_empty() {
    return Err("required inventory must contain at least one topic")
  }
  if targets.is_empty() {
    return Err("collection must contain at least one target document")
  }
  for index, item in required_topics {
    match TopicSpec::new(item.topic_id, item.title) {
      Err(e) => return Err("required item " + index.to_string() + ": " + e)
      Ok(_) => ()
    }
  }
  let seen : Array[String] = []
  for (document, topics) in targets {
    if contains_string(seen, document) {
      return Err("duplicate target document: " + document)
    }
    seen.push(document)
    for index, item in topics {
      match TopicSpec::new(item.topic_id, item.title) {
        Err(e) => return Err(document + " item " + index.to_string() + ": " + e)
        Ok(_) => ()
      }
    }
  }
  Ok(compare_collection(required_document, required_topics, targets))
}

///|
pub fn CollectionReport::to_text(self : CollectionReport) -> String {
  let mut text = "collection: " +
    self.required_document +
    " against " +
    self.target_count().to_string() +
    " targets: " +
    self.covered_in_all().to_string() +
    "/" +
    self.required().to_string() +
    " covered in all, " +
    self.covered_in_any().to_string() +
    "/" +
    self.required().to_string() +
    " in any\n"
  for target in self.targets {
    let report = target.report()
    text = text +
      "- " +
      target.document() +
      ": " +
      report.covered().to_string() +
      "/" +
      report.required().to_string() +
      " covered\n"
    for issue in report.issues() {
      text = text + "    - " + issue.describe() + "\n"
    }
  }
  text
}

///|
pub fn CollectionReport::to_json(self : CollectionReport) -> String {
  let mut targets = "["
  for i in 0..<self.targets.length() {
    if i > 0 {
      targets = targets + ","
    }
    let target = self.targets[i]
    targets = targets + target_report_json(target, self.required_document)
  }
  targets = targets + "]"
  "{\"required_document\":\"" +
  json_escape(self.required_document) +
  "\",\"required\":" +
  self.required().to_string() +
  ",\"target_count\":" +
  self.target_count().to_string() +
  ",\"covered_in_all\":" +
  self.covered_in_all().to_string() +
  ",\"covered_in_any\":" +
  self.covered_in_any().to_string() +
  ",\"clean\":" +
  self.is_clean().to_string() +
  ",\"targets\":" +
  targets +
  "}"
}

///|
fn target_report_json(
  target : TargetReport,
  required_document : String,
) -> String {
  let report = target.report()
  let mut issues = "["
  for i in 0..<report.issues().length() {
    if i > 0 {
      issues = issues + ","
    }
    issues = issues +
      issue_json(report.issues()[i], required_document, target.document())
  }
  issues = issues + "]"
  "{\"document\":\"" +
  json_escape(target.document()) +
  "\",\"required\":" +
  report.required().to_string() +
  ",\"covered\":" +
  report.covered().to_string() +
  ",\"clean\":" +
  report.is_clean().to_string() +
  ",\"issues\":" +
  issues +
  "}"
}

///|
pub fn CollectionReport::to_sarif(self : CollectionReport) -> String {
  let flat : Array[(AuditIssue, String, String)] = []
  for target in self.targets {
    let report = target.report()
    for issue in report.issues() {
      flat.push((issue, self.required_document, target.document()))
    }
  }
  let sorted = sort_flat_results(flat)
  let mut results = "["
  for i in 0..<sorted.length() {
    if i > 0 {
      results = results + ","
    }
    let (issue, source_doc, target_doc) = sorted[i]
    results = results + sarif_result(issue, source_doc, target_doc)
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
fn sort_flat_results(
  flat : Array[(AuditIssue, String, String)],
) -> Array[(AuditIssue, String, String)] {
  let mut remaining = flat.copy()
  let out : Array[(AuditIssue, String, String)] = []
  while remaining.length() > 0 {
    let mut best = 0
    let mut i = 1
    while i < remaining.length() {
      let (issue_a, _, _) = remaining[i]
      let (issue_b, _, _) = remaining[best]
      if issue_less(issue_a, issue_b) {
        best = i
      }
      i += 1
    }
    out.push(remaining[best])
    let next : Array[(AuditIssue, String, String)] = []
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
/// Apply a baseline to every target report. Returns the suppressed
/// collection plus baseline ids that no longer match any issue anywhere.
pub fn CollectionReport::apply_baseline(
  self : CollectionReport,
  accepted : Array[String],
) -> (CollectionReport, Array[String]) {
  let stale : Array[String] = []
  let targets : Array[TargetReport] = []
  for target in self.targets {
    let applied = target.report().apply_baseline(accepted)
    for id in applied.unused_topic_ids() {
      if !contains_string(stale, id) {
        stale.push(id)
      }
    }
    targets.push({ document: target.document(), report: applied.report(), })
  }
  let suppressed = {
    required_document: self.required_document,
    required_ids: self.required_ids,
    targets,
  }
  (suppressed, stale)
}

///|
fn sort_target_reports(reports : Array[TargetReport]) -> Array[TargetReport] {
  let mut remaining = reports.copy()
  let out : Array[TargetReport] = []
  while remaining.length() > 0 {
    let mut best = 0
    let mut i = 1
    while i < remaining.length() {
      if str_less(remaining[i].document(), remaining[best].document()) {
        best = i
      }
      i += 1
    }
    out.push(remaining[best])
    let next : Array[TargetReport] = []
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
fn unique_required_ids(topics : Array[TopicSpec]) -> Array[String] {
  let seen : Array[String] = []
  for item in topics {
    if !contains_string(seen, item.topic_id) {
      seen.push(item.topic_id)
    }
  }
  seen
}

///|
fn is_missing(issues : Array[AuditIssue], wanted : String) -> Bool {
  for issue in issues {
    match issue {
      Missing(id, _) => if id == wanted { return true }
      _ => ()
    }
  }
  false
}
