///|
/// Lifecycle state of an issue when one audit run is compared to the previous
/// run. Identity is the stable `(kind, topic_id)` pair, so a missing topic
/// that becomes an orphan is not silently treated as the same issue.
pub enum LifecycleState {
  New
  Resolved
  StillOpen
}

///|
pub fn LifecycleState::label(self : LifecycleState) -> String {
  match self {
    New => "new"
    Resolved => "resolved"
    StillOpen => "still_open"
  }
}

///|
pub struct LifecycleEntry {
  state : LifecycleState
  topic_id : String
  kind : String
  title : String
}

///|
pub fn LifecycleEntry::state(self : LifecycleEntry) -> LifecycleState {
  self.state
}

///|
pub fn LifecycleEntry::topic_id(self : LifecycleEntry) -> String {
  self.topic_id
}

///|
pub fn LifecycleEntry::kind(self : LifecycleEntry) -> String {
  self.kind
}

///|
pub fn LifecycleEntry::title(self : LifecycleEntry) -> String {
  self.title
}

///|
/// Version-trend comparison between two audit runs against the same required
/// inventory. `stale_suppressions` carries baseline ids that no longer match
/// any current issue, so the lifecycle report can surface cleanup work too.
pub struct LifecycleReport {
  previous_required : Int32
  previous_covered : Int32
  current_required : Int32
  current_covered : Int32
  entries : Array[LifecycleEntry]
  stale_suppressions : Array[String]
}

///|
pub fn LifecycleReport::previous_required(self : LifecycleReport) -> Int32 {
  self.previous_required
}

///|
pub fn LifecycleReport::previous_covered(self : LifecycleReport) -> Int32 {
  self.previous_covered
}

///|
pub fn LifecycleReport::current_required(self : LifecycleReport) -> Int32 {
  self.current_required
}

///|
pub fn LifecycleReport::current_covered(self : LifecycleReport) -> Int32 {
  self.current_covered
}

///|
pub fn LifecycleReport::covered_delta(self : LifecycleReport) -> Int32 {
  self.current_covered - self.previous_covered
}

///|
pub fn LifecycleReport::entries(
  self : LifecycleReport,
) -> Array[LifecycleEntry] {
  self.entries.copy()
}

///|
pub fn LifecycleReport::stale_suppressions(
  self : LifecycleReport,
) -> Array[String] {
  self.stale_suppressions.copy()
}

///|
/// An open lifecycle entry: a newly introduced issue or one still present.
/// Resolved issues are improvements and do not fail the lifecycle gate.
pub fn LifecycleReport::has_open(self : LifecycleReport) -> Bool {
  for entry in self.entries {
    match entry.state() {
      New | StillOpen => return true
      Resolved => ()
    }
  }
  false
}

///|
pub fn diff_reports(
  previous : CoverageReport,
  current : CoverageReport,
  stale_suppressions : Array[String],
) -> LifecycleReport {
  let prev_issues = previous.issues()
  let curr_issues = current.issues()
  let entries : Array[LifecycleEntry] = []
  for curr in curr_issues {
    let prev_match = find_issue(prev_issues, issue_key(curr))
    match prev_match {
      Some(_) =>
        entries.push({
          state: StillOpen,
          topic_id: curr.topic_id(),
          kind: curr.kind(),
          title: issue_title(curr),
        })
      None =>
        entries.push({
          state: New,
          topic_id: curr.topic_id(),
          kind: curr.kind(),
          title: issue_title(curr),
        })
    }
  }
  for prev in prev_issues {
    if find_issue(curr_issues, issue_key(prev)) is None {
      entries.push({
        state: Resolved,
        topic_id: prev.topic_id(),
        kind: prev.kind(),
        title: issue_title(prev),
      })
    }
  }
  {
    previous_required: previous.required(),
    previous_covered: previous.covered(),
    current_required: current.required(),
    current_covered: current.covered(),
    entries: sort_entries(entries),
    stale_suppressions: unique_sorted(stale_suppressions),
  }
}

///|
pub fn LifecycleReport::to_text(self : LifecycleReport) -> String {
  let mut text = "lifecycle: previous " +
    self.previous_covered.to_string() +
    "/" +
    self.previous_required.to_string() +
    " covered -> current " +
    self.current_covered.to_string() +
    "/" +
    self.current_required.to_string() +
    " covered (delta " +
    self.covered_delta().to_string() +
    ")\n"
  for entry in self.entries {
    text = text +
      "- " +
      entry.state().label() +
      " " +
      entry.kind() +
      ": " +
      entry.topic_id()
    if entry.title() != "" {
      text = text + " (" + entry.title() + ")"
    }
    text = text + "\n"
  }
  if !self.stale_suppressions.is_empty() {
    text = text +
      "stale suppressions: " +
      self.stale_suppressions.join(", ") +
      "\n"
  }
  text
}

///|
pub fn LifecycleReport::to_json(self : LifecycleReport) -> String {
  let mut entries = "["
  for i in 0..<self.entries.length() {
    if i > 0 {
      entries = entries + ","
    }
    let entry = self.entries[i]
    entries = entries +
      "{\"state\":\"" +
      entry.state().label() +
      "\",\"kind\":\"" +
      json_escape(entry.kind()) +
      "\",\"topic_id\":\"" +
      json_escape(entry.topic_id()) +
      "\",\"title\":\"" +
      json_escape(entry.title()) +
      "\"}"
  }
  entries = entries + "]"
  let mut stale = "["
  for i in 0..<self.stale_suppressions.length() {
    if i > 0 {
      stale = stale + ","
    }
    stale = stale + "\"" + json_escape(self.stale_suppressions[i]) + "\""
  }
  stale = stale + "]"
  "{\"previous\":{\"required\":" +
  self.previous_required.to_string() +
  ",\"covered\":" +
  self.previous_covered.to_string() +
  "},\"current\":{\"required\":" +
  self.current_required.to_string() +
  ",\"covered\":" +
  self.current_covered.to_string() +
  "},\"covered_delta\":" +
  self.covered_delta().to_string() +
  ",\"open\":" +
  self.has_open().to_string() +
  ",\"entries\":" +
  entries +
  ",\"stale_suppressions\":" +
  stale +
  "}"
}

///|
fn issue_key(issue : AuditIssue) -> String {
  issue.kind() + ":" + issue.topic_id()
}

///|
fn find_issue(issues : Array[AuditIssue], key : String) -> AuditIssue? {
  for issue in issues {
    if issue_key(issue) == key {
      return Some(issue)
    }
  }
  None
}

///|
fn issue_title(issue : AuditIssue) -> String {
  match issue {
    Missing(_, title) => title
    Duplicate(_, document, _) => document
    Orphan(_, title) => title
  }
}

///|
fn state_rank(state : LifecycleState) -> Int32 {
  match state {
    New => 0
    StillOpen => 1
    Resolved => 2
  }
}

///|
fn entry_less(a : LifecycleEntry, b : LifecycleEntry) -> Bool {
  let ra = state_rank(a.state())
  let rb = state_rank(b.state())
  if ra != rb {
    return ra < rb
  }
  if a.kind() != b.kind() {
    return str_less(a.kind(), b.kind())
  }
  str_less(a.topic_id(), b.topic_id())
}

///|
fn sort_entries(entries : Array[LifecycleEntry]) -> Array[LifecycleEntry] {
  let mut remaining = entries.copy()
  let out : Array[LifecycleEntry] = []
  while remaining.length() > 0 {
    let mut best = 0
    let mut i = 1
    while i < remaining.length() {
      if entry_less(remaining[i], remaining[best]) {
        best = i
      }
      i += 1
    }
    out.push(remaining[best])
    let next : Array[LifecycleEntry] = []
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
fn unique_sorted(values : Array[String]) -> Array[String] {
  let seen : Array[String] = []
  for value in values {
    if !contains_string(seen, value) {
      seen.push(value)
    }
  }
  let mut remaining = seen.copy()
  let out : Array[String] = []
  while remaining.length() > 0 {
    let mut best = 0
    let mut i = 1
    while i < remaining.length() {
      if str_less(remaining[i], remaining[best]) {
        best = i
      }
      i += 1
    }
    out.push(remaining[best])
    let next : Array[String] = []
    for j in 0..<remaining.length() {
      if j != best {
        next.push(remaining[j])
      }
    }
    remaining = next
  }
  out
}
