///|
/// Per-topic trend across several chronological audit runs against the same
/// required inventory. Unlike the two-run lifecycle diff, this view keeps
/// every release side by side: for each required topic it records the first
/// and last release where it was covered, the number of releases covering it,
/// and the per-release presence curve. Entry order is deterministic by topic
/// id; release order is the chronological order supplied by the caller.
pub struct TrendEntry {
  topic_id : String
  title : String
  first : Int32
  last : Int32
  covered_count : Int32
  present : Array[Bool]
}

///|
pub fn TrendEntry::topic_id(self : TrendEntry) -> String {
  self.topic_id
}

///|
pub fn TrendEntry::title(self : TrendEntry) -> String {
  self.title
}

///|
pub fn TrendEntry::first(self : TrendEntry) -> Int32 {
  self.first
}

///|
pub fn TrendEntry::last(self : TrendEntry) -> Int32 {
  self.last
}

///|
pub fn TrendEntry::covered_count(self : TrendEntry) -> Int32 {
  self.covered_count
}

///|
pub fn TrendEntry::present(self : TrendEntry) -> Array[Bool] {
  self.present.copy()
}

///|
/// One release point in the trend: how many required topics were covered and
/// whether that release's report carried any issue at all.
pub struct TrendRelease {
  label : String
  required : Int32
  covered : Int32
  clean : Bool
  issues : Array[AuditIssue]
}

///|
pub fn TrendRelease::label(self : TrendRelease) -> String {
  self.label
}

///|
pub fn TrendRelease::required(self : TrendRelease) -> Int32 {
  self.required
}

///|
pub fn TrendRelease::covered(self : TrendRelease) -> Int32 {
  self.covered
}

///|
pub fn TrendRelease::clean(self : TrendRelease) -> Bool {
  self.clean
}

///|
pub fn TrendRelease::issues(self : TrendRelease) -> Array[AuditIssue] {
  self.issues.copy()
}

///|
pub struct TrendReport {
  required_document : String
  labels : Array[String]
  required : Int32
  releases : Array[TrendRelease]
  entries : Array[TrendEntry]
}

///|
pub fn TrendReport::labels(self : TrendReport) -> Array[String] {
  self.labels.copy()
}

///|
pub fn TrendReport::required(self : TrendReport) -> Int32 {
  self.required
}

///|
pub fn TrendReport::release_count(self : TrendReport) -> Int32 {
  self.releases.length()
}

///|
pub fn TrendReport::releases(self : TrendReport) -> Array[TrendRelease] {
  self.releases.copy()
}

///|
pub fn TrendReport::entries(self : TrendReport) -> Array[TrendEntry] {
  self.entries.copy()
}

///|
/// A trend gate passes only when every release report is clean.
pub fn TrendReport::is_clean(self : TrendReport) -> Bool {
  for release in self.releases {
    if !release.clean() {
      return false
    }
  }
  true
}

///|
pub fn TrendReport::has_open(self : TrendReport) -> Bool {
  !self.is_clean()
}

///|
/// Build a side-by-side trend from a required inventory and a chronologically
/// ordered list of `(label, target topics)` pairs.
pub fn build_trend(
  required_document : String,
  required_topics : Array[TopicSpec],
  targets : Array[(String, Array[TopicSpec])],
) -> TrendReport {
  let required_ids : Array[String] = []
  let titles : Array[(String, String)] = []
  for spec in required_topics {
    if !contains_string(required_ids, spec.topic_id) {
      required_ids.push(spec.topic_id)
      titles.push((spec.topic_id, spec.title))
    }
  }
  let reports : Array[CoverageReport] = []
  let releases : Array[TrendRelease] = []
  let labels : Array[String] = []
  for (label, topics) in targets {
    let report = compare_inventory(
      required_document, required_topics, label, topics,
    )
    reports.push(report)
    releases.push({
      label,
      required: report.required(),
      covered: report.covered(),
      clean: report.is_clean(),
      issues: report.issues(),
    })
    labels.push(label)
  }
  let entries : Array[TrendEntry] = []
  for id in required_ids {
    let present : Array[Bool] = []
    let mut first = -1
    let mut last = -1
    let mut count = 0
    for i in 0..<reports.length() {
      let covered = !is_missing_topic(reports[i].issues(), id)
      present.push(covered)
      if covered {
        if first < 0 {
          first = i
        }
        last = i
        count += 1
      }
    }
    entries.push({
      topic_id: id,
      title: find_title(titles, id),
      first,
      last,
      covered_count: count,
      present,
    })
  }
  {
    required_document,
    labels,
    required: required_ids.length(),
    releases,
    entries: sort_trend_entries(entries),
  }
}

///|
/// Fail-closed trend entry point. Rejects an empty required inventory, an empty
/// target list, duplicate release labels, and invalid specs before any report
/// is built.
pub fn build_trend_checked(
  required_document : String,
  required_topics : Array[TopicSpec],
  targets : Array[(String, Array[TopicSpec])],
) -> Result[TrendReport, String] {
  if required_topics.is_empty() {
    return Err("required inventory must contain at least one topic")
  }
  if targets.is_empty() {
    return Err("trend must contain at least one release")
  }
  for index, item in required_topics {
    match TopicSpec::new(item.topic_id, item.title) {
      Err(e) => return Err("required item " + index.to_string() + ": " + e)
      Ok(_) => ()
    }
  }
  let seen : Array[String] = []
  for (label, topics) in targets {
    if label.trim() == "" {
      return Err("release label must not be empty")
    }
    if contains_string(seen, label) {
      return Err("duplicate release label: " + label)
    }
    seen.push(label)
    for index, item in topics {
      match TopicSpec::new(item.topic_id, item.title) {
        Err(e) => return Err(label + " item " + index.to_string() + ": " + e)
        Ok(_) => ()
      }
    }
  }
  Ok(build_trend(required_document, required_topics, targets))
}

///|
pub fn TrendReport::to_text(self : TrendReport) -> String {
  let mut text = "trend: " +
    self.required.to_string() +
    " required across " +
    self.release_count().to_string() +
    " releases\n"
  for release in self.releases {
    text = text +
      "- " +
      release.label() +
      ": " +
      release.covered().to_string() +
      "/" +
      release.required().to_string() +
      " covered"
    if !release.clean() {
      text = text + " (has issues)"
    }
    text = text + "\n"
  }
  for entry in self.entries {
    text = text +
      "- " +
      entry.topic_id() +
      " (" +
      entry.title() +
      "): covered " +
      entry.covered_count().to_string() +
      "/" +
      self.release_count().to_string() +
      ", first " +
      entry.first().to_string() +
      ", last " +
      entry.last().to_string()
    let flags = entry.present().map(fn(p) { p.to_string() })
    text = text + " [" + flags.join(", ") + "]\n"
  }
  text
}

///|
/// SARIF 2.1.0 report for the trend view. Every issue carried by any release
/// (missing, duplicate, orphan) is emitted as one finding. Results keep a
/// deterministic order: topic id ascending, then release index ascending.
/// A clean trend produces an empty `results` array.
pub fn TrendReport::to_sarif(self : TrendReport) -> String {
  let findings : Array[(AuditIssue, Int32, String)] = []
  for i in 0..<self.releases.length() {
    let release = self.releases[i]
    for issue in release.issues() {
      findings.push((issue, i, release.label()))
    }
  }
  let sorted = sort_trend_findings(findings)
  let mut results = "["
  for i in 0..<sorted.length() {
    if i > 0 {
      results = results + ","
    }
    let (issue, _, label) = sorted[i]
    results = results + sarif_result(issue, label, label)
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
fn sort_trend_findings(
  findings : Array[(AuditIssue, Int32, String)],
) -> Array[(AuditIssue, Int32, String)] {
  let mut remaining = findings.copy()
  let out : Array[(AuditIssue, Int32, String)] = []
  while remaining.length() > 0 {
    let mut best = 0
    let mut i = 1
    while i < remaining.length() {
      if str_less(remaining[i].0.topic_id(), remaining[best].0.topic_id()) {
        best = i
      } else if remaining[i].0.topic_id() == remaining[best].0.topic_id() {
        if remaining[i].1 < remaining[best].1 {
          best = i
        }
      }
      i += 1
    }
    out.push(remaining[best])
    let next : Array[(AuditIssue, Int32, String)] = []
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
pub fn TrendReport::to_json(self : TrendReport) -> String {
  let mut labels = "["
  for i in 0..<self.labels.length() {
    if i > 0 {
      labels = labels + ","
    }
    labels = labels + "\"" + json_escape(self.labels[i]) + "\""
  }
  labels = labels + "]"
  let mut releases = "["
  for i in 0..<self.releases.length() {
    if i > 0 {
      releases = releases + ","
    }
    let release = self.releases[i]
    releases = releases +
      "{\"label\":\"" +
      json_escape(release.label()) +
      "\",\"required\":" +
      release.required().to_string() +
      ",\"covered\":" +
      release.covered().to_string() +
      ",\"clean\":" +
      release.clean().to_string() +
      "}"
  }
  releases = releases + "]"
  let mut entries = "["
  for i in 0..<self.entries.length() {
    if i > 0 {
      entries = entries + ","
    }
    entries = entries + entry_json(self.entries[i])
  }
  entries = entries + "]"
  "{\"labels\":" +
  labels +
  ",\"required\":" +
  self.required.to_string() +
  ",\"releases\":" +
  releases +
  ",\"clean\":" +
  self.is_clean().to_string() +
  ",\"entries\":" +
  entries +
  "}"
}

///|
fn entry_json(entry : TrendEntry) -> String {
  let mut present = "["
  for i in 0..<entry.present().length() {
    if i > 0 {
      present = present + ","
    }
    present = present + entry.present()[i].to_string()
  }
  present = present + "]"
  "{\"topic_id\":\"" +
  json_escape(entry.topic_id()) +
  "\",\"title\":\"" +
  json_escape(entry.title()) +
  "\",\"first\":" +
  entry.first().to_string() +
  ",\"last\":" +
  entry.last().to_string() +
  ",\"covered_count\":" +
  entry.covered_count().to_string() +
  ",\"present\":" +
  present +
  "}"
}

///|
fn find_title(titles : Array[(String, String)], wanted : String) -> String {
  for (id, title) in titles {
    if id == wanted {
      return title
    }
  }
  ""
}

///|
fn is_missing_topic(issues : Array[AuditIssue], wanted : String) -> Bool {
  for issue in issues {
    match issue {
      Missing(id, _) => if id == wanted { return true }
      _ => ()
    }
  }
  false
}

///|
fn sort_trend_entries(entries : Array[TrendEntry]) -> Array[TrendEntry] {
  let mut remaining = entries.copy()
  let out : Array[TrendEntry] = []
  while remaining.length() > 0 {
    let mut best = 0
    let mut i = 1
    while i < remaining.length() {
      if str_less(remaining[i].topic_id(), remaining[best].topic_id()) {
        best = i
      }
      i += 1
    }
    out.push(remaining[best])
    let next : Array[TrendEntry] = []
    for j in 0..<remaining.length() {
      if j != best {
        next.push(remaining[j])
      }
    }
    remaining = next
  }
  out
}
