///|
/// Version tag of the lockfile schema. A reader fails closed on any other
/// value so a future format change cannot be misread as this version.
pub const LOCKFILE_VERSION : Int32 = 1

///|
/// Version tag of the content-hash algorithm recorded in a lockfile.
pub const LOCK_HASH_ALGORITHM_VERSION : String = "fnv1a-64-v1"

///|
/// One normalized topic entry recorded in a baseline lockfile. `source` is a
/// logical label (normally the input's base name), never a machine path.
pub struct LockTopic {
  id : String
  source : String
  required : Bool
}

///|
pub fn LockTopic::id(self : LockTopic) -> String {
  self.id
}

///|
pub fn LockTopic::source(self : LockTopic) -> String {
  self.source
}

///|
pub fn LockTopic::required(self : LockTopic) -> Bool {
  self.required
}

///|
/// Deterministic baseline lockfile: schema version, hash-algorithm version,
/// source content fingerprint and a stable id-sorted topic list. It carries no
/// timestamp, no machine path and no random order.
pub struct TopicLock {
  lockfile_version : Int32
  hash_algorithm_version : String
  content_hash : String
  topics : Array[LockTopic]
}

///|
pub fn TopicLock::lockfile_version(self : TopicLock) -> Int32 {
  self.lockfile_version
}

///|
pub fn TopicLock::hash_algorithm_version(self : TopicLock) -> String {
  self.hash_algorithm_version
}

///|
pub fn TopicLock::content_hash(self : TopicLock) -> String {
  self.content_hash
}

///|
pub fn TopicLock::topics(self : TopicLock) -> Array[LockTopic] {
  self.topics.copy()
}

///|
fn is_lower_hex(text : String) -> Bool {
  if text.length() != 16 {
    return false
  }
  for c in text {
    let ok = (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')
    if !ok {
      return false
    }
  }
  true
}

///|
/// FNV-1a 64-bit over explicit UTF-8 bytes. Iterating Unicode scalar values
/// and encoding them by hand keeps the result identical on every backend, so
/// the same source text produces the same 16-character lowercase hex digest
/// on native, wasm, wasm-gc and js. CR characters are dropped before hashing
/// so LF and CRLF checkouts of the same file produce the same fingerprint.
pub fn lock_content_hash(text : String) -> String {
  let mut hash : UInt64 = 0xcbf29ce484222325UL
  let prime : UInt64 = 0x100000001b3UL
  for c in text {
    if c == '\r' {
      continue
    }
    let n = c.to_int()
    if n <= 0x7F {
      hash = (hash ^ n.to_uint64()) * prime
    } else if n <= 0x7FF {
      hash = (hash ^ (0xC0 | (n >> 6)).to_uint64()) * prime
      hash = (hash ^ (0x80 | (n & 0x3F)).to_uint64()) * prime
    } else if n <= 0xFFFF {
      hash = (hash ^ (0xE0 | (n >> 12)).to_uint64()) * prime
      hash = (hash ^ (0x80 | ((n >> 6) & 0x3F)).to_uint64()) * prime
      hash = (hash ^ (0x80 | (n & 0x3F)).to_uint64()) * prime
    } else {
      hash = (hash ^ (0xF0 | (n >> 18)).to_uint64()) * prime
      hash = (hash ^ (0x80 | ((n >> 12) & 0x3F)).to_uint64()) * prime
      hash = (hash ^ (0x80 | ((n >> 6) & 0x3F)).to_uint64()) * prime
      hash = (hash ^ (0x80 | (n & 0x3F)).to_uint64()) * prime
    }
  }
  let hex = "0123456789abcdef"
  let sb = StringBuilder()
  for i in 0..<16 {
    let shift = (15 - i) * 4
    let nibble = ((hash >> shift) & 0xFUL).to_int()
    sb.write_char(hex.get_char(nibble).unwrap())
  }
  sb.to_string()
}

///|
/// Reduce an input path or URL to a portable logical source label: the final
/// path segment after `?`/`#` removal. No directory, drive letter or machine
/// path survives, so the generated lockfile is portable across checkouts.
pub fn normalize_lock_source(path : String) -> Result[String, String] {
  let mut cut = path.length()
  for i in 0..<path.length() {
    if path[i] == '?' || path[i] == '#' {
      cut = i
      break
    }
  }
  let cleaned = path[:cut].trim().to_owned()
  if cleaned == "" {
    return Err("lock source must not be empty")
  }
  let mut start = 0
  for i in 0..<cleaned.length() {
    if cleaned[i] == '/' || cleaned[i] == '\\' {
      start = i + 1
    }
  }
  let base = cleaned[start:].to_owned()
  if base == "" || base == "." || base == ".." {
    return Err("lock source has no file name: " + path)
  }
  for c in base {
    if c == ':' || c == '\r' || c == '\n' || c == '\t' || c.to_int() < 0x20 {
      return Err("invalid lock source label: " + path)
    }
  }
  Ok(base)
}

///|
/// Validate a `source` field read from a lockfile. Relative segments are
/// allowed, but absolute paths, Windows drive letters, backslashes, parent
/// traversal and control characters are rejected so a lockfile can never smuggle
/// a machine path.
fn validate_lock_source_label(label : String) -> Result[Unit, String] {
  if label == "" {
    return Err("lockfile topic \"source\" must not be empty")
  }
  if label.trim().to_owned() != label {
    return Err("lockfile topic \"source\" must not have surrounding whitespace")
  }
  if label.has_prefix("/") {
    return Err(
      "lockfile topic \"source\" must be a logical label, not an absolute path",
    )
  }
  for c in label {
    if c == '\\' ||
      c == ':' ||
      c == '\r' ||
      c == '\n' ||
      c == '\t' ||
      c.to_int() < 0x20 {
      return Err("lockfile topic \"source\" is not a portable label: " + label)
    }
  }
  for segment in label.split("/") {
    if segment == ".." || segment == "." {
      return Err(
        "lockfile topic \"source\" must not contain path traversal: " + label,
      )
    }
  }
  Ok(())
}

///|
/// Explicit code-unit lexicographic comparison. `String::compare` uses SHORTLEX
/// order (length first), which would order `beta` before `alpha-...`; lockfile
/// ordering must be stable and reader-obvious on every backend.
fn lock_compare(a : String, b : String) -> Int32 {
  if a == b {
    return 0
  }
  let n = if a.length() < b.length() { a.length() } else { b.length() }
  let mut i = 0
  while i < n {
    if a[i] != b[i] {
      return if a[i] < b[i] { -1 } else { 1 }
    }
    i += 1
  }
  if a.length() < b.length() {
    -1
  } else {
    1
  }
}

///|
/// Normalize a source inventory into a deterministic lockfile. Every topic is
/// marked required, entries are sorted by id, the source label is reduced to a
/// portable base name and the whole source content is fingerprinted.
pub fn build_topic_lock(
  source : String,
  content : String,
  topics : Array[TopicSpec],
) -> Result[TopicLock, String] {
  let label = match normalize_lock_source(source) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  if topics.is_empty() {
    return Err("source inventory must contain at least one topic")
  }
  let entries : Array[LockTopic] = []
  for item in topics {
    let id = item.topic_id
    if id == "" {
      return Err("source inventory contains an empty topic id")
    }
    for c in id {
      if !is_id_char(c) {
        return Err("invalid topic id in source inventory: " + id)
      }
    }
    for existing in entries {
      if existing.id == id {
        return Err("duplicate topic id in source inventory: " + id)
      }
    }
    entries.push({ id, source: label, required: true, })
  }
  entries.sort_by((a, b) => lock_compare(a.id, b.id))
  Ok({
    lockfile_version: LOCKFILE_VERSION,
    hash_algorithm_version: LOCK_HASH_ALGORITHM_VERSION,
    content_hash: lock_content_hash(content),
    topics: entries,
  })
}

///|
/// Deterministic UTF-8 (no BOM) JSON serialization of a lockfile: fixed field
/// order, two-space indentation, LF line endings and one trailing newline. The
/// topic list is re-sorted by id so the same input always gives identical bytes.
pub fn encode_topic_lock(lock : TopicLock) -> String {
  let entries = lock.topics.copy()
  entries.sort_by((a, b) => lock_compare(a.id, b.id))
  let sb = StringBuilder()
  sb.write_string("{\n")
  sb.write_string(
    "  \"lockfileVersion\": " + lock.lockfile_version.to_string() + ",\n",
  )
  sb.write_string(
    "  \"hashAlgorithmVersion\": \"" +
    json_escape(lock.hash_algorithm_version) +
    "\",\n",
  )
  sb.write_string(
    "  \"contentHash\": \"" + json_escape(lock.content_hash) + "\",\n",
  )
  if entries.is_empty() {
    sb.write_string("  \"topics\": []\n")
  } else {
    sb.write_string("  \"topics\": [\n")
    for i, item in entries {
      sb.write_string("    {\n")
      sb.write_string("      \"id\": \"" + json_escape(item.id) + "\",\n")
      sb.write_string("      \"source\": \"" + json_escape(item.source) + "\"")
      if item.required {
        sb.write_string(",\n      \"required\": true")
      }
      sb.write_string("\n    }")
      if i + 1 < entries.length() {
        sb.write_string(",")
      }
      sb.write_string("\n")
    }
    sb.write_string("  ]\n")
  }
  sb.write_string("}\n")
  sb.to_string()
}

///|
/// Strict lockfile reader. Bad JSON, a BOM, a missing or wrong field, an
/// unknown schema/hash algorithm version, an invalid hash, an invalid id, a
/// duplicate id or a missing topic list all fail closed with a message.
pub fn parse_topic_lock(text : String) -> Result[TopicLock, String] {
  if text.has_prefix("\u{FEFF}") {
    return Err("lockfile must be UTF-8 without BOM")
  }
  let root = @json.parse(text) catch {
    err => return Err("invalid lockfile JSON: " + err.to_string())
  }
  let members = match root {
    Object(members) => members
    _ => return Err("lockfile root must be a JSON object")
  }
  let version = match members.get("lockfileVersion") {
    None => return Err("lockfile missing \"lockfileVersion\"")
    Some(Number(value, ..)) =>
      if value == 1.0 {
        1
      } else {
        return Err("unsupported lockfileVersion: " + value.to_string())
      }
    Some(_) => return Err("lockfile \"lockfileVersion\" must be a number")
  }
  let algorithm = match members.get("hashAlgorithmVersion") {
    None => return Err("lockfile missing \"hashAlgorithmVersion\"")
    Some(String(value)) => value
    Some(_) => return Err("lockfile \"hashAlgorithmVersion\" must be a string")
  }
  if algorithm != LOCK_HASH_ALGORITHM_VERSION {
    return Err("unsupported hashAlgorithmVersion: " + algorithm)
  }
  let content_hash = match members.get("contentHash") {
    None => return Err("lockfile missing \"contentHash\"")
    Some(String(value)) => value
    Some(_) => return Err("lockfile \"contentHash\" must be a string")
  }
  if !is_lower_hex(content_hash) {
    return Err(
      "lockfile \"contentHash\" must be 16 lowercase hex characters for " +
      LOCK_HASH_ALGORITHM_VERSION,
    )
  }
  let raw_topics = match members.get("topics") {
    None => return Err("lockfile missing \"topics\"")
    Some(Array(items)) => items
    Some(_) => return Err("lockfile \"topics\" must be an array")
  }
  if raw_topics.is_empty() {
    return Err("lockfile \"topics\" must contain at least one topic")
  }
  let topics : Array[LockTopic] = []
  for index, item in raw_topics {
    let prefix = "lockfile topic " + index.to_string()
    let entry = match item {
      Object(entry) => entry
      _ => return Err(prefix + " must be a JSON object")
    }
    let id = match entry.get("id") {
      None => return Err(prefix + ": missing \"id\"")
      Some(String(value)) => value
      Some(_) => return Err(prefix + ": \"id\" must be a string")
    }
    if id == "" || id.trim().to_owned() != id {
      return Err(prefix + ": \"id\" must not be empty or padded")
    }
    for c in id {
      if !is_id_char(c) {
        return Err(prefix + ": invalid topic id: " + id)
      }
    }
    let source = match entry.get("source") {
      None => return Err(prefix + ": missing \"source\"")
      Some(String(value)) => value
      Some(_) => return Err(prefix + ": \"source\" must be a string")
    }
    match validate_lock_source_label(source) {
      Err(e) => return Err(prefix + ": " + e)
      Ok(_) => ()
    }
    let required = match entry.get("required") {
      None => false
      Some(True) => true
      Some(False) => false
      Some(_) => return Err(prefix + ": \"required\" must be a boolean")
    }
    for existing in topics {
      if existing.id == id {
        return Err("duplicate topic id in lockfile: " + id)
      }
    }
    topics.push({ id, source, required, })
  }
  topics.sort_by((a, b) => lock_compare(a.id, b.id))
  Ok({
    lockfile_version: version,
    hash_algorithm_version: algorithm,
    content_hash,
    topics,
  })
}

///|
/// One baseline-drift record: the same topic id kept or changed its source
/// label or required marker compared with the locked baseline.
pub struct LockDrift {
  id : String
  baseline_source : String
  current_source : String
  baseline_required : Bool
  current_required : Bool
}

///|
pub fn LockDrift::id(self : LockDrift) -> String {
  self.id
}

///|
pub fn LockDrift::baseline_source(self : LockDrift) -> String {
  self.baseline_source
}

///|
pub fn LockDrift::current_source(self : LockDrift) -> String {
  self.current_source
}

///|
pub fn LockDrift::baseline_required(self : LockDrift) -> Bool {
  self.baseline_required
}

///|
pub fn LockDrift::current_required(self : LockDrift) -> Bool {
  self.current_required
}

///|
/// Comparison of a locked baseline against the current source inventory and
/// the target document/manifest. It distinguishes exactly three outcomes:
/// `missing` (in the baseline, absent from the target), `added` (new in the
/// target, listed but not a failure) and `baseline-drift` (the same id changed
/// its source label or required marker relative to the current source).
pub struct LockComparison {
  source_label : String
  baseline_topics : Int32
  target_topics : Int32
  missing : Array[String]
  added : Array[String]
  drift : Array[LockDrift]
}

///|
pub fn LockComparison::source_label(self : LockComparison) -> String {
  self.source_label
}

///|
pub fn LockComparison::baseline_topics(self : LockComparison) -> Int32 {
  self.baseline_topics
}

///|
pub fn LockComparison::target_topics(self : LockComparison) -> Int32 {
  self.target_topics
}

///|
pub fn LockComparison::missing(self : LockComparison) -> Array[String] {
  self.missing.copy()
}

///|
pub fn LockComparison::added(self : LockComparison) -> Array[String] {
  self.added.copy()
}

///|
pub fn LockComparison::drift(self : LockComparison) -> Array[LockDrift] {
  self.drift.copy()
}

///|
pub fn LockComparison::is_clean(self : LockComparison) -> Bool {
  self.missing.is_empty() && self.drift.is_empty()
}

///|
/// Independent exit-code semantics for lockfile baselines: `0` clean (added
/// entries may be listed), `1` missing entries only, `3` baseline drift. Drift
/// takes precedence over missing; a stale/usage/input error remains `2` and is
/// raised outside this report.
pub fn LockComparison::exit_code(self : LockComparison) -> Int32 {
  if !self.drift.is_empty() {
    3
  } else if !self.missing.is_empty() {
    1
  } else {
    0
  }
}

///|
/// Compare a lockfile baseline against the current source manifest and the
/// target manifest. `current_source_path_or_label` is reduced to the same
/// portable base name used when generating the lockfile. Every topic listed
/// by the current source manifest is treated as required.
pub fn compare_topic_lock(
  baseline : TopicLock,
  current_source_path_or_label : String,
  current_source : Array[TopicSpec],
  target : Array[TopicSpec],
) -> Result[LockComparison, String] {
  let current_label = match
    normalize_lock_source(current_source_path_or_label) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  let current_ids : Array[String] = []
  for item in current_source {
    if !contains_string(current_ids, item.topic_id) {
      current_ids.push(item.topic_id)
    }
  }
  let target_ids : Array[String] = []
  for item in target {
    if !contains_string(target_ids, item.topic_id) {
      target_ids.push(item.topic_id)
    }
  }
  let baseline_entries = baseline.topics.copy()
  baseline_entries.sort_by((a, b) => lock_compare(a.id, b.id))
  let baseline_ids : Array[String] = []
  let missing : Array[String] = []
  let drift : Array[LockDrift] = []
  for entry in baseline_entries {
    baseline_ids.push(entry.id)
    if !contains_string(target_ids, entry.id) {
      if !contains_string(missing, entry.id) {
        missing.push(entry.id)
      }
    }
    if contains_string(current_ids, entry.id) &&
      (entry.source != current_label || !entry.required) {
      drift.push({
        id: entry.id,
        baseline_source: entry.source,
        current_source: current_label,
        baseline_required: entry.required,
        current_required: true,
      })
    }
  }
  let added : Array[String] = []
  for id in target_ids {
    if !contains_string(baseline_ids, id) && !contains_string(added, id) {
      added.push(id)
    }
  }
  added.sort_by((a, b) => lock_compare(a, b))
  Ok({
    source_label: current_label,
    baseline_topics: baseline.topics.length(),
    target_topics: target_ids.length(),
    missing,
    added,
    drift,
  })
}

///|
pub fn LockComparison::to_text(self : LockComparison) -> String {
  let sb = StringBuilder()
  sb.write_string(
    "lock baseline vs target: " +
    self.baseline_topics.to_string() +
    " baseline topics, " +
    self.target_topics.to_string() +
    " target topics\n",
  )
  sb.write_string("missing (" + self.missing.length().to_string() + "):\n")
  for id in self.missing {
    sb.write_string("- " + id + "\n")
  }
  sb.write_string("added (" + self.added.length().to_string() + "):\n")
  for id in self.added {
    sb.write_string("- " + id + "\n")
  }
  sb.write_string("baseline-drift (" + self.drift.length().to_string() + "):\n")
  for item in self.drift {
    let mut line = "- " + item.id + ": "
    let mut first = true
    if item.baseline_source != item.current_source {
      line = line +
        "source \"" +
        item.baseline_source +
        "\" -> \"" +
        item.current_source +
        "\""
      first = false
    }
    if item.baseline_required != item.current_required {
      if !first {
        line = line + ", "
      }
      line = line +
        "required " +
        item.baseline_required.to_string() +
        " -> " +
        item.current_required.to_string()
    }
    sb.write_string(line + "\n")
  }
  sb.to_string()
}

///|
fn lock_drift_json(item : LockDrift) -> String {
  "{\"id\":\"" +
  json_escape(item.id) +
  "\",\"baselineSource\":\"" +
  json_escape(item.baseline_source) +
  "\",\"currentSource\":\"" +
  json_escape(item.current_source) +
  "\",\"baselineRequired\":" +
  item.baseline_required.to_string() +
  ",\"currentRequired\":" +
  item.current_required.to_string() +
  "}"
}

///|
pub fn LockComparison::to_json(self : LockComparison) -> String {
  let mut missing = "["
  for i, id in self.missing {
    if i > 0 {
      missing = missing + ","
    }
    missing = missing + "\"" + json_escape(id) + "\""
  }
  missing = missing + "]"
  let mut added = "["
  for i, id in self.added {
    if i > 0 {
      added = added + ","
    }
    added = added + "\"" + json_escape(id) + "\""
  }
  added = added + "]"
  let mut drift = "["
  for i, item in self.drift {
    if i > 0 {
      drift = drift + ","
    }
    drift = drift + lock_drift_json(item)
  }
  drift = drift + "]"
  "{\"kind\":\"facet-lock-comparison\",\"source\":\"" +
  json_escape(self.source_label) +
  "\",\"baselineTopics\":" +
  self.baseline_topics.to_string() +
  ",\"targetTopics\":" +
  self.target_topics.to_string() +
  ",\"clean\":" +
  self.is_clean().to_string() +
  ",\"exitCode\":" +
  self.exit_code().to_string() +
  ",\"missing\":" +
  missing +
  ",\"added\":" +
  added +
  ",\"baselineDrift\":" +
  drift +
  "}"
}

///|
fn lock_sarif_result(rule : String, id : String, message : String) -> String {
  "{\"ruleId\":\"" +
  rule +
  "\",\"level\":\"warning\",\"message\":{\"text\":\"" +
  json_escape(message) +
  "\"},\"locations\":[{\"physicalLocation\":{\"artifactLocation\":{\"uri\":\"" +
  json_escape("facet.lock.json") +
  "\"}}}],\"properties\":{\"topic_id\":\"" +
  json_escape(id) +
  "\",\"kind\":\"" +
  rule +
  "\"}}"
}

///|
/// SARIF 2.1.0 view of a lock comparison. `missing` and `baseline-drift` are
/// emitted as results in deterministic id order; `added` is informational and
/// stays in the text/JSON report.
pub fn LockComparison::to_sarif(self : LockComparison) -> String {
  let results : Array[String] = []
  for id in self.missing {
    results.push(
      lock_sarif_result("missing", id, "missing topic " + id + " from target"),
    )
  }
  for item in self.drift {
    let mut message = "baseline-drift " + item.id
    if item.baseline_source != item.current_source {
      message = message +
        ": source \"" +
        item.baseline_source +
        "\" -> \"" +
        item.current_source +
        "\""
    }
    if item.baseline_required != item.current_required {
      message = message +
        ": required " +
        item.baseline_required.to_string() +
        " -> " +
        item.current_required.to_string()
    }
    results.push(lock_sarif_result("baseline-drift", item.id, message))
  }
  let mut body = "["
  for i, result in results {
    if i > 0 {
      body = body + ","
    }
    body = body + result
  }
  body = body + "]"
  "{\"$schema\":\"https://json.schemastore.org/sarif-2.1.0.json\"," +
  "\"version\":\"2.1.0\",\"runs\":[{\"tool\":{\"driver\":{" +
  "\"name\":\"moon-facet\",\"informationUri\":\"https://github.com/Duckweed-yhb/moon-facet\"," +
  "\"rules\":[" +
  "{\"id\":\"missing\",\"shortDescription\":{\"text\":\"Locked baseline topic absent from the target document\"}}," +
  "{\"id\":\"baseline-drift\",\"shortDescription\":{\"text\":\"Same topic id changed its source label or required marker relative to the lockfile\"}}" +
  "]}},\"results\":" +
  body +
  "}]}"
}
