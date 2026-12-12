///|
/// Minimal YAML reader for specification documents.
///
/// This is a format bridge, not a general YAML implementation. A YAML document
/// is turned into `@json.Json` and then handed to the **same** shape dispatch
/// and adapters as its JSON form (`parse_yaml_inventory` below), so identity
/// rules, `$ref` resolution and error codes stay in one place instead of
/// growing a second, parallel pipeline.
///
/// Supported syntax: block mappings and sequences, plain / single-quoted /
/// double-quoted scalars, flow collections (`[]`, `{}`, nested), literal (`|`)
/// and folded (`>`) block scalars with chomping indicators, comments, and the
/// `---` / `...` document markers.
///
/// Rejected with an error rather than guessed: tab indentation, anchors and
/// aliases (`&a`, `*a`), tags (`!!str`), complex keys (`? `), a second document,
/// duplicate mapping keys, and any line whose structure the reader cannot
/// decide. A YAML document that cannot be understood never becomes an empty
/// capability list.
pub fn parse_yaml(text : String) -> Result[@json.Json, String] {
  let lines : Array[String] = []
  for raw in text.split("\n") {
    lines.push(drop_cr(raw.to_owned()))
  }
  let source : YamlSource = { lines, cursor: 0, }
  source.skip_ignorable()
  guard source.cursor < source.lines.length() else { return Ok(Json::null()) }
  let line = source.lines[source.cursor]
  let indent = match line_indent(line) {
    Err(e) => return Err(e + " (line " + (source.cursor + 1).to_string() + ")")
    Ok(v) => v
  }
  let node = match parse_node(source, indent) {
    Err(e) => return Err(e)
    Ok(v) => v
  }
  source.skip_ignorable()
  guard source.cursor >= source.lines.length() else {
    return Err(
      "unsupported YAML: unexpected content at line " +
      (source.cursor + 1).to_string() +
      " (a second document is not supported)",
    )
  }
  Ok(node)
}

///|
/// Parse YAML inventory input through the shared shape dispatch: a document
/// carrying `paths` / `channels` goes to the API-spec adapter, everything else
/// is read as a capability list. The dispatch itself is shared with the JSON
/// adapter, so adding YAML added no new identity rule.
pub fn parse_yaml_inventory(text : String) -> Result[Array[TopicSpec], String] {
  parse_yaml_inventory_with(
    text,
    "spec.yaml",
    no_external_files(),
    depth=Operations,
  )
}

///|
/// YAML entry with an explicit loader and depth: the YAML document is read into
/// `@json.Json` and then follows exactly the JSON path (shape dispatch, spec
/// adapter, `$ref` resolution, capability ids).
pub fn parse_yaml_inventory_with(
  text : String,
  base : String,
  load : DocLoader,
  depth~ : SpecDepth = Operations,
) -> Result[Array[TopicSpec], String] {
  let root = match parse_yaml(text) {
    Err(e) => return Err(e)
    Ok(v) => v
  }
  dispatch_inventory_root(root, base, load, depth)
}

///|
priv struct YamlSource {
  lines : Array[String]
  mut cursor : Int32
}

///|
fn YamlSource::skip_ignorable(self : YamlSource) -> Unit {
  while self.cursor < self.lines.length() {
    let content = strip_comment(self.lines[self.cursor])
    let trimmed = content.trim().to_owned()
    if trimmed == "" || trimmed == "---" || trimmed == "..." {
      self.cursor += 1
    } else {
      break
    }
  }
}

///|
fn drop_cr(line : String) -> String {
  if line.has_suffix("\r") {
    line[:line.length() - 1].to_owned()
  } else {
    line
  }
}

///|
/// Leading space count of one line. A tab inside the indentation is refused:
/// YAML forbids it, and guessing a width would silently change the tree.
fn line_indent(line : String) -> Result[Int32, String] {
  let mut i = 0
  while i < line.length() && line[i] == ' ' {
    i += 1
  }
  if i < line.length() && line[i] == '\t' {
    return Err("unsupported YAML: tab indentation")
  }
  Ok(i)
}

///|
/// Drop a trailing comment. `#` opens a comment only at the start of a value or
/// after whitespace, and never inside a quoted scalar.
fn strip_comment(text : String) -> String {
  let mut i = 0
  let mut in_single = false
  let mut in_double = false
  while i < text.length() {
    let c = text[i]
    if in_double {
      if c == '\\' {
        i += 2
      } else {
        if c == '"' {
          in_double = false
        }
        i += 1
      }
    } else if in_single {
      if c == '\'' {
        in_single = false
      }
      i += 1
    } else if c == '"' {
      in_double = true
      i += 1
    } else if c == '\'' {
      in_single = true
      i += 1
    } else if c == '#' && (i == 0 || text[i - 1] == ' ') {
      return text[:i].to_owned()
    } else {
      i += 1
    }
  }
  text
}

///|
fn content_at(line : String, indent : Int32) -> String {
  strip_comment(line[indent:].to_owned()).trim_end().to_owned()
}

///|
fn is_seq_item(content : String) -> Bool {
  content == "-" || content.has_prefix("- ")
}

///|
fn is_block_scalar(content : String) -> Bool {
  content.has_prefix("|") || content.has_prefix(">")
}

///|
/// Split `key: rest` at the first `:` that is followed by a space or the end of
/// the line, ignoring colons inside quotes, flow collections and URLs.
fn split_key(content : String) -> (String, String)? {
  let mut i = 0
  let mut in_single = false
  let mut in_double = false
  let mut depth = 0
  while i < content.length() {
    let c = content[i]
    if in_double {
      if c == '\\' {
        i += 2
        continue
      }
      if c == '"' {
        in_double = false
      }
      i += 1
      continue
    }
    if in_single {
      if c == '\'' {
        in_single = false
      }
      i += 1
      continue
    }
    if c == '"' {
      in_double = true
      i += 1
      continue
    }
    if c == '\'' {
      in_single = true
      i += 1
      continue
    }
    if c == '[' || c == '{' {
      depth += 1
      i += 1
      continue
    }
    if c == ']' || c == '}' {
      depth -= 1
      i += 1
      continue
    }
    if c == ':' && depth == 0 {
      if i + 1 >= content.length() || content[i + 1] == ' ' {
        let key = content[:i].to_owned().trim().to_owned()
        let rest = content[i + 1:].to_owned().trim().to_owned()
        return Some((key, rest))
      }
    }
    i += 1
  }
  None
}

///|
fn parse_node(
  source : YamlSource,
  indent : Int32,
) -> Result[@json.Json, String] {
  source.skip_ignorable()
  guard source.cursor < source.lines.length() else { return Ok(Json::null()) }
  let line = source.lines[source.cursor]
  let line_no = source.cursor + 1
  let actual = match line_indent(line) {
    Err(e) => return Err(e + " (line " + line_no.to_string() + ")")
    Ok(v) => v
  }
  if actual < indent {
    return Ok(Json::null())
  }
  let content = content_at(line, actual)
  if content == "" {
    source.cursor += 1
    return parse_node(source, indent)
  }
  if is_seq_item(content) {
    return parse_sequence(source, actual)
  }
  if split_key(content) is Some(_) {
    return parse_mapping(source, actual)
  }
  source.cursor += 1
  if is_block_scalar(content) {
    return parse_block_scalar(source, actual - 1, content)
  }
  parse_scalar_text(content)
}

///|
fn parse_mapping(
  source : YamlSource,
  indent : Int32,
) -> Result[@json.Json, String] {
  let map : Map[String, @json.Json] = Map([])
  while true {
    source.skip_ignorable()
    if source.cursor >= source.lines.length() {
      break
    }
    let line = source.lines[source.cursor]
    let line_no = source.cursor + 1
    let actual = match line_indent(line) {
      Err(e) => return Err(e + " (line " + line_no.to_string() + ")")
      Ok(v) => v
    }
    if actual < indent {
      break
    }
    if actual > indent {
      return Err(
        "unsupported YAML: unexpected indentation at line " +
        line_no.to_string(),
      )
    }
    let content = content_at(line, actual)
    if content == "" {
      source.cursor += 1
      continue
    }
    if is_seq_item(content) {
      return Err(
        "unsupported YAML: sequence item where a key was expected at line " +
        line_no.to_string(),
      )
    }
    let (raw_key, rest) = match split_key(content) {
      None =>
        return Err(
          "unsupported YAML: expected \"key: value\" at line " +
          line_no.to_string(),
        )
      Some(pair) => pair
    }
    let key = match unquote_key(raw_key) {
      Err(e) => return Err(e + " (line " + line_no.to_string() + ")")
      Ok(v) => v
    }
    if key == "" {
      return Err("unsupported YAML: empty key at line " + line_no.to_string())
    }
    if map.contains(key) {
      return Err("duplicate key \"" + key + "\" at line " + line_no.to_string())
    }
    source.cursor += 1
    let value = match parse_value(source, actual, rest) {
      Err(e) => return Err(e)
      Ok(v) => v
    }
    map.set(key, value)
  }
  Ok(Json::object(map))
}

///|
fn parse_value(
  source : YamlSource,
  key_indent : Int32,
  rest : String,
) -> Result[@json.Json, String] {
  if rest == "" {
    source.skip_ignorable()
    guard source.cursor < source.lines.length() else { return Ok(Json::null()) }
    let next = source.lines[source.cursor]
    let next_indent = match line_indent(next) {
      Err(e) => return Err(e)
      Ok(v) => v
    }
    if next_indent > key_indent {
      return parse_node(source, next_indent)
    }
    return Ok(Json::null())
  }
  if is_block_scalar(rest) {
    return parse_block_scalar(source, key_indent, rest)
  }
  parse_scalar_text(rest)
}

///|
fn parse_sequence(
  source : YamlSource,
  indent : Int32,
) -> Result[@json.Json, String] {
  let items : Array[@json.Json] = []
  while true {
    source.skip_ignorable()
    if source.cursor >= source.lines.length() {
      break
    }
    let line = source.lines[source.cursor]
    let line_no = source.cursor + 1
    let actual = match line_indent(line) {
      Err(e) => return Err(e + " (line " + line_no.to_string() + ")")
      Ok(v) => v
    }
    if actual < indent {
      break
    }
    if actual > indent {
      return Err(
        "unsupported YAML: unexpected indentation at line " +
        line_no.to_string(),
      )
    }
    let content = content_at(line, actual)
    if content == "" {
      source.cursor += 1
      continue
    }
    if !is_seq_item(content) {
      break
    }
    let after = content[1:].to_owned()
    let mut spaces = 0
    while spaces < after.length() && after[spaces] == ' ' {
      spaces += 1
    }
    let item_indent = actual + 1 + spaces
    let body = after.trim().to_owned()
    if body == "" {
      source.cursor += 1
      source.skip_ignorable()
      let mut value = Json::null()
      if source.cursor < source.lines.length() {
        let inner = match line_indent(source.lines[source.cursor]) {
          Err(e) => return Err(e)
          Ok(v) => v
        }
        if inner > actual {
          value = match parse_node(source, inner) {
            Err(e) => return Err(e)
            Ok(v) => v
          }
        }
      }
      items.push(value)
      continue
    }
    if is_block_scalar(body) {
      source.cursor += 1
      let scalar = match parse_block_scalar(source, actual, body) {
        Err(e) => return Err(e)
        Ok(v) => v
      }
      items.push(scalar)
      continue
    }
    if split_key(body) is Some(_) {
      // An inline mapping item: rewrite this line at its own column so the
      // single mapping parser handles it, then continue the sequence.
      let mut prefix = ""
      for _ in 0..<item_indent {
        prefix = prefix + " "
      }
      source.lines[source.cursor] = prefix + body
      let nested = match parse_mapping(source, item_indent) {
        Err(e) => return Err(e)
        Ok(v) => v
      }
      items.push(nested)
      continue
    }
    source.cursor += 1
    let item = match parse_scalar_text(body) {
      Err(e) => return Err(e)
      Ok(v) => v
    }
    items.push(item)
  }
  Ok(Json::array(items))
}

///|
/// Read a literal (`|`) or folded (`>`) block scalar. Lines belong to the block
/// while they are blank or indented deeper than the indicator's parent.
fn parse_block_scalar(
  source : YamlSource,
  parent_indent : Int32,
  indicator : String,
) -> Result[@json.Json, String] {
  let folded = indicator.has_prefix(">")
  let chomp = parse_chomp(indicator)
  let collected : Array[String] = []
  let mut block_indent = -1
  while source.cursor < source.lines.length() {
    let line = source.lines[source.cursor]
    if line.trim().to_owned() == "" {
      collected.push("")
      source.cursor += 1
      continue
    }
    let ind = match line_indent(line) {
      Err(e) => return Err(e)
      Ok(v) => v
    }
    if ind <= parent_indent {
      break
    }
    if block_indent < 0 {
      block_indent = ind
    }
    if ind < block_indent {
      break
    }
    collected.push(line[block_indent:].to_owned())
    source.cursor += 1
  }
  let mut body = ""
  if folded {
    let mut previous_blank = true
    for part in collected {
      if part == "" {
        body = body + "\n"
        previous_blank = true
      } else if previous_blank {
        body = body + part
        previous_blank = false
      } else {
        body = body + " " + part
      }
    }
  } else {
    let mut first = true
    for part in collected {
      if first {
        body = part
        first = false
      } else {
        body = body + "\n" + part
      }
    }
  }
  let trimmed = body.trim_end().to_owned()
  let value = if trimmed == "" {
    ""
  } else if chomp == 1 {
    body + "\n"
  } else if chomp == -1 {
    trimmed
  } else {
    trimmed + "\n"
  }
  Ok(Json::string(value))
}

///|
/// `-` strips the trailing newline, `+` keeps every trailing one, the default
/// clips to a single one.
fn parse_chomp(indicator : String) -> Int32 {
  let mut i = 1
  let mut chomp = 0
  while i < indicator.length() {
    let c = indicator[i]
    if c == '-' {
      chomp = -1
    } else if c == '+' {
      chomp = 1
    }
    i += 1
  }
  chomp
}

///|
fn unquote_key(raw : String) -> Result[String, String] {
  if raw == "" {
    return Ok("")
  }
  if raw[0] == '"' || raw[0] == '\'' {
    match read_quoted(raw, 0) {
      Err(e) => return Err(e)
      Ok((value, next)) =>
        if raw[next:].to_owned().trim().to_owned() != "" {
          return Err("unsupported YAML: trailing text after a quoted key")
        } else {
          return Ok(value)
        }
    }
  }
  if raw.has_prefix("&") || raw.has_prefix("*") || raw.has_prefix("!!") {
    return Err("unsupported YAML: anchors, aliases and tags")
  }
  if raw.has_prefix("? ") {
    return Err("unsupported YAML: complex keys")
  }
  Ok(raw)
}

///|
/// Parse one inline scalar: quoted string, flow collection, or plain scalar.
fn parse_scalar_text(text : String) -> Result[@json.Json, String] {
  if text == "" {
    return Ok(Json::null())
  }
  let first = text[0]
  if first == '"' || first == '\'' {
    let (value, next) = match read_quoted(text, 0) {
      Err(e) => return Err(e)
      Ok(pair) => pair
    }
    guard text[next:].to_owned().trim().to_owned() == "" else {
      return Err("unsupported YAML: trailing text after a quoted scalar")
    }
    return Ok(Json::string(value))
  }
  if first == '[' || first == '{' {
    let reader : FlowReader = { text, pos: 0, }
    let value = match reader.value() {
      Err(e) => return Err(e)
      Ok(v) => v
    }
    reader.skip_spaces()
    guard reader.pos >= text.length() else {
      return Err("unsupported YAML: trailing text after a flow collection")
    }
    return Ok(value)
  }
  if text.has_prefix("&") || text.has_prefix("*") || text.has_prefix("!!") {
    return Err("unsupported YAML: anchors, aliases and tags")
  }
  Ok(plain_scalar(text))
}

///|
/// Plain scalar classification: only JSON's own scalar shapes are recognised,
/// so a title such as `backup: nightly` stays the string `nightly`.
fn plain_scalar(text : String) -> @json.Json {
  let lower = text.to_lower()
  if text == "~" || lower == "null" {
    return Json::null()
  }
  if lower == "true" || lower == "false" {
    let parsed = @json.parse(lower) catch { _ => return Json::string(text) }
    return parsed
  }
  if is_json_number(text) {
    let parsed = @json.parse(text) catch { _ => return Json::string(text) }
    return parsed
  }
  Json::string(text)
}

///|
fn is_json_number(text : String) -> Bool {
  let mut i = 0
  if i < text.length() && text[i] == '-' {
    i += 1
  }
  let mut digits = 0
  while i < text.length() && text[i] >= '0' && text[i] <= '9' {
    digits += 1
    i += 1
  }
  if digits == 0 {
    return false
  }
  if i < text.length() && text[i] == '.' {
    i += 1
    let mut frac = 0
    while i < text.length() && text[i] >= '0' && text[i] <= '9' {
      frac += 1
      i += 1
    }
    if frac == 0 {
      return false
    }
  }
  if i < text.length() && (text[i] == 'e' || text[i] == 'E') {
    i += 1
    if i < text.length() && (text[i] == '+' || text[i] == '-') {
      i += 1
    }
    let mut exp = 0
    while i < text.length() && text[i] >= '0' && text[i] <= '9' {
      exp += 1
      i += 1
    }
    if exp == 0 {
      return false
    }
  }
  i == text.length()
}

///|
/// Read a single- or double-quoted scalar starting at `start`; returns the
/// value and the index just past the closing quote.
fn read_quoted(text : String, start : Int32) -> Result[(String, Int32), String] {
  let quote = match text.get_char(start) {
    None => return Err("unsupported YAML: missing quote")
    Some(c) => c
  }
  let mut i = start + 1
  let mut out = ""
  while i < text.length() {
    let c = match text.get_char(i) {
      None => return Err("unsupported YAML: unterminated quoted scalar")
      Some(c) => c
    }
    if quote == '\'' {
      if c == '\'' {
        // In a single-quoted scalar `''` is a literal quote.
        if text.get_char(i + 1) is Some(next) && next == '\'' {
          out = out + "'"
          i += 2
          continue
        }
        return Ok((out, i + 1))
      }
      out = out + c.to_string()
      i += 1
      continue
    }
    if c == '\\' {
      guard i + 1 < text.length() else {
        return Err("unsupported YAML: unterminated escape")
      }
      let escaped = match text.get_char(i + 1) {
        None => return Err("unsupported YAML: unterminated escape")
        Some(c) => c
      }
      if escaped == 'n' {
        out = out + "\n"
      } else if escaped == 't' {
        out = out + "\t"
      } else if escaped == 'r' {
        out = out + "\r"
      } else if escaped == '0' {
        out = out + "\u{0}"
      } else if escaped == '"' {
        out = out + "\""
      } else if escaped == '\\' {
        out = out + "\\"
      } else if escaped == '/' {
        out = out + "/"
      } else {
        return Err("unsupported YAML: escape \\" + escaped.to_string())
      }
      i += 2
      continue
    }
    if c == '"' {
      return Ok((out, i + 1))
    }
    out = out + c.to_string()
    i += 1
  }
  Err("unsupported YAML: unterminated quoted scalar")
}

///|
priv struct FlowReader {
  text : String
  mut pos : Int32
}

///|
fn FlowReader::skip_spaces(self : FlowReader) -> Unit {
  while self.pos < self.text.length() && self.text[self.pos] == ' ' {
    self.pos += 1
  }
}

///|
fn FlowReader::value(self : FlowReader) -> Result[@json.Json, String] {
  self.skip_spaces()
  guard self.pos < self.text.length() else {
    return Err("unsupported YAML: unexpected end of flow collection")
  }
  let c = self.text[self.pos]
  if c == '[' {
    return self.sequence()
  }
  if c == '{' {
    return self.mapping()
  }
  if c == '"' || c == '\'' {
    let (value, next) = match read_quoted(self.text, self.pos) {
      Err(e) => return Err(e)
      Ok(pair) => pair
    }
    self.pos = next
    return Ok(Json::string(value))
  }
  let start = self.pos
  while self.pos < self.text.length() {
    let ch = self.text[self.pos]
    if ch == ',' || ch == ']' || ch == '}' {
      break
    }
    self.pos += 1
  }
  let raw = self.text[start:self.pos].to_owned().trim().to_owned()
  Ok(plain_scalar(raw))
}

///|
fn FlowReader::sequence(self : FlowReader) -> Result[@json.Json, String] {
  self.pos += 1
  let items : Array[@json.Json] = []
  while true {
    self.skip_spaces()
    guard self.pos < self.text.length() else {
      return Err("unsupported YAML: unterminated flow sequence")
    }
    if self.text[self.pos] == ']' {
      self.pos += 1
      return Ok(Json::array(items))
    }
    let value = match self.value() {
      Err(e) => return Err(e)
      Ok(v) => v
    }
    items.push(value)
    self.skip_spaces()
    guard self.pos < self.text.length() else {
      return Err("unsupported YAML: unterminated flow sequence")
    }
    if self.text[self.pos] == ',' {
      self.pos += 1
      continue
    }
    if self.text[self.pos] == ']' {
      self.pos += 1
      return Ok(Json::array(items))
    }
    return Err("unsupported YAML: expected , or ] in a flow sequence")
  }
  abort("unreachable")
}

///|
fn FlowReader::mapping(self : FlowReader) -> Result[@json.Json, String] {
  self.pos += 1
  let map : Map[String, @json.Json] = Map([])
  while true {
    self.skip_spaces()
    guard self.pos < self.text.length() else {
      return Err("unsupported YAML: unterminated flow mapping")
    }
    if self.text[self.pos] == '}' {
      self.pos += 1
      return Ok(Json::object(map))
    }
    let key = match self.key() {
      Err(e) => return Err(e)
      Ok(v) => v
    }
    if map.contains(key) {
      return Err("duplicate key \"" + key + "\" in a flow mapping")
    }
    self.skip_spaces()
    guard self.pos < self.text.length() && self.text[self.pos] == ':' else {
      return Err("unsupported YAML: expected : after a flow mapping key")
    }
    self.pos += 1
    let value = match self.value() {
      Err(e) => return Err(e)
      Ok(v) => v
    }
    map.set(key, value)
    self.skip_spaces()
    guard self.pos < self.text.length() else {
      return Err("unsupported YAML: unterminated flow mapping")
    }
    if self.text[self.pos] == ',' {
      self.pos += 1
      continue
    }
    if self.text[self.pos] == '}' {
      self.pos += 1
      return Ok(Json::object(map))
    }
    return Err("unsupported YAML: expected , or } in a flow mapping")
  }
  abort("unreachable")
}

///|
fn FlowReader::key(self : FlowReader) -> Result[String, String] {
  self.skip_spaces()
  guard self.pos < self.text.length() else {
    return Err("unsupported YAML: missing flow mapping key")
  }
  let c = self.text[self.pos]
  if c == '"' || c == '\'' {
    let (value, next) = match read_quoted(self.text, self.pos) {
      Err(e) => return Err(e)
      Ok(pair) => pair
    }
    self.pos = next
    return Ok(value)
  }
  let start = self.pos
  while self.pos < self.text.length() {
    let ch = self.text[self.pos]
    if ch == ':' || ch == ',' || ch == '}' {
      break
    }
    self.pos += 1
  }
  let raw = self.text[start:self.pos].to_owned().trim().to_owned()
  if raw == "" {
    return Err("unsupported YAML: empty flow mapping key")
  }
  Ok(raw)
}
