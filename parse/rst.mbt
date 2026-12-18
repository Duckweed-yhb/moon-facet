// parse/rst.mbt — 从 reStructuredText 文本抽出标题子集与每节字数。
//
// 只支持两种标题形式：
// 1. underline-only：标题行 + 全 `=`/`-`/`~`/`^`/`"` 的下划线行；
// 2. overline+underline：上、下两条同字符装饰线夹住标题行。
// 装饰字符按 reStructuredText 常用顺序映射：`=` 1 级、`-` 2 级、`~` 3 级、`^` 4 级、`"` 5 级。
// 下划线/上划线长度必须不少于标题行字符数；空标题不算标题；其他装饰字符忽略。
// 标题行与装饰线必须顶格（缩进的 literal block 示例不算标题）。
// 另按 docutils 规范支持过渡块（transition）：顶格、4 个及以上同一可打印
// ASCII 标点字符组成的行，前后各须有空行，且不得位于节/文档首尾或紧邻
// 另一过渡块。合法过渡块是结构而非正文，不计入节字数、也不当标题；不满足
// 条件的标点行退回普通正文，由调用方按原文处理。
// 另按 docutils《reStructuredText Markup Specification》§2.5.5 Field Lists
// 解析顶层字段列表（`:name: body`，字段名可含空格、字段体可为空或续行缩进，
// 空行后仍缩进的段落属于同一字段体）；字段列表识别由 `parse_rst_field_lists`
// 提供，标题与每节字数抽取口径不变。
// 字数口径与 Markdown 相同：非空白字符数（空格、制表符、回车不计）。

///|
fn rst_adornment(line : String) -> (Char, Int32)? {
  let trimmed = line.trim().to_owned()
  if trimmed == "" {
    return None
  }
  let chars = chars_of(trimmed)
  let first = chars[0]
  if first != '=' &&
    first != '-' &&
    first != '~' &&
    first != '^' &&
    first != '\"' {
    return None
  }
  for c in chars {
    if c != first {
      return None
    }
  }
  Some((first, chars.length()))
}

///|
fn rst_indented(line : String) -> Bool {
  let chars = chars_of(line)
  chars.length() > 0 && (chars[0] == ' ' || chars[0] == '\t')
}

///|
fn rst_blank(line : String) -> Bool {
  line.trim().to_owned() == ""
}

///|
/// docutils 过渡块标记：顶格、4 个及以上同一可打印 ASCII 标点字符。
/// 只检查单行形状；空行与首尾/相邻约束由 `rst_transition_at` 结合上下文判断。
fn rst_is_transition_marker(line : String) -> Bool {
  if rst_indented(line) {
    return false
  }
  let trimmed = line.trim().to_owned()
  if trimmed == "" {
    return false
  }
  let chars = chars_of(trimmed)
  if chars.length() < 4 {
    return false
  }
  let first = chars[0]
  if !first.is_ascii_punctuation() {
    return false
  }
  for c in chars {
    if c != first {
      return false
    }
  }
  true
}

///|
fn rst_prev_nonblank(lines : Array[String], from : Int32) -> Int32? {
  let mut i = from
  while i >= 0 {
    if !rst_blank(lines[i]) {
      return Some(i)
    }
    i -= 1
  }
  None
}

///|
fn rst_next_nonblank(lines : Array[String], from : Int32) -> Int32? {
  let mut i = from
  while i < lines.length() {
    if !rst_blank(lines[i]) {
      return Some(i)
    }
    i += 1
  }
  None
}

///|
/// docutils《reStructuredText Markup Specification》§Transitions：
/// 过渡块是 4 个及以上重复标点组成的水平线，前后必须有空行，不得位于节/文档
/// 的开头或结尾，也不得与另一个过渡块相邻。`cur_len == 0` 表示当前节还没有
/// 任何正文（过渡块不能作为一节的第一项）；向后看下一个非空行，若是标题起始
/// 或不存在，则视为节/文档结尾，不接受。
fn rst_transition_at(lines : Array[String], i : Int32, cur_len : Int32) -> Bool {
  if cur_len == 0 {
    return false
  }
  let count = lines.length()
  if i <= 0 || i + 1 >= count {
    return false
  }
  if !rst_blank(lines[i - 1]) || !rst_blank(lines[i + 1]) {
    return false
  }
  if !rst_is_transition_marker(lines[i]) {
    return false
  }
  match rst_prev_nonblank(lines, i - 1) {
    None => return false
    Some(prev) => if rst_is_transition_marker(lines[prev]) { return false }
  }
  match rst_next_nonblank(lines, i + 1) {
    None => return false
    Some(next) => {
      if rst_is_transition_marker(lines[next]) {
        return false
      }
      if rst_heading_at(lines, next) is Some(_) {
        return false
      }
    }
  }
  true
}

///|
fn rst_level(ch : Char) -> Int32 {
  if ch == '=' {
    1
  } else if ch == '-' {
    2
  } else if ch == '~' {
    3
  } else if ch == '^' {
    4
  } else {
    5
  }
}

///|
fn rst_heading_at(lines : Array[String], i : Int32) -> (Int32, String, Int32)? {
  let count = lines.length()
  if i >= count || rst_indented(lines[i]) {
    return None
  }
  let raw = lines[i].trim().to_owned()
  // overline + underline：装饰线 / 标题 / 同字符装饰线。
  match rst_adornment(raw) {
    Some((over_ch, over_len)) =>
      if i + 2 < count &&
        !rst_indented(lines[i + 1]) &&
        !rst_indented(lines[i + 2]) {
        let title = lines[i + 1].trim().to_owned()
        if title != "" {
          let title_len = chars_of(title).length()
          match rst_adornment(lines[i + 2]) {
            Some((under_ch, under_len)) =>
              if under_ch == over_ch &&
                over_len >= title_len &&
                under_len >= title_len {
                return Some((rst_level(over_ch), title, 3))
              }
            None => ()
          }
        }
      }
    None => ()
  }
  // A pure adornment line is never a title (for example `=====\n=====`).
  match rst_adornment(raw) {
    Some(_) => return None
    None => ()
  }
  // underline-only：标题 / 装饰线。
  if raw == "" || i + 1 >= count || rst_indented(lines[i + 1]) {
    return None
  }
  match rst_adornment(lines[i + 1]) {
    Some((under_ch, under_len)) =>
      if under_len >= chars_of(raw).length() {
        return Some((rst_level(under_ch), raw, 2))
      }
    None => ()
  }
  None
}

///|
/// 按行解析 reStructuredText 标题子集，返回标题序列；标题之前的正文不计入任何节。
pub fn parse_rst_sections(text : String) -> Array[Section] {
  let lines : Array[String] = []
  for view in text.split("\n") {
    lines.push(view.to_owned())
  }
  let out : Array[Section] = []
  let mut cur_level = 0
  let mut cur_title = ""
  let mut cur_len = 0
  let mut has_cur = false
  let mut i = 0
  while i < lines.length() {
    match rst_heading_at(lines, i) {
      Some((lv, title, consumed)) => {
        if has_cur {
          out.push({ level: cur_level, title: cur_title, body_len: cur_len, })
        }
        cur_level = lv
        cur_title = title
        cur_len = 0
        has_cur = true
        i += consumed
      }
      None => {
        if has_cur {
          let skip_transition = rst_transition_at(lines, i, cur_len)
          if !skip_transition {
            cur_len += count_nonspace(lines[i])
          }
        }
        i += 1
      }
    }
  }
  if has_cur {
    out.push({ level: cur_level, title: cur_title, body_len: cur_len, })
  }
  out
}

///|
/// A parsed reStructuredText field (`:name: body`) from a field list.
pub struct RstField {
  name : String
  body : String
  body_len : Int32
}

///|
pub fn RstField::name(self : RstField) -> String {
  self.name
}

///|
/// Normalized field body: continuation lines are dedented/trimmed and a blank
/// line between indented paragraphs is preserved as `\n\n`.
pub fn RstField::body(self : RstField) -> String {
  self.body
}

///|
pub fn RstField::body_len(self : RstField) -> Int32 {
  self.body_len
}

///|
/// A reStructuredText field list: one or more consecutive fields.
pub struct RstFieldList {
  fields : Array[RstField]
}

///|
pub fn RstFieldList::fields(self : RstFieldList) -> Array[RstField] {
  self.fields.copy()
}

///|
/// Parse a top-level field marker `:name: body` into `(name, inline_body)`.
/// Rules follow docutils Field Lists (`field_marker`): the marker starts in
/// column 1, the opening colon is not followed by `:` or whitespace, the name
/// may contain spaces (with `\` escapes), the closing colon must be followed
/// by whitespace or end of line, and an empty inline body is allowed.
fn rst_field_marker(line : String) -> (String, String)? {
  if rst_indented(line) {
    return None
  }
  let chars = chars_of(line)
  if chars.length() < 3 || chars[0] != ':' {
    return None
  }
  let second = chars[1]
  if second == ':' || second == ' ' || second == '\t' {
    return None
  }
  let mut name = ""
  let mut i = 1
  let mut closing = -1
  while i < chars.length() {
    let c = chars[i]
    if c == '\\' && i + 1 < chars.length() {
      name = name + chars[i + 1].to_string()
      i += 2
      continue
    }
    if c == ':' {
      let followed = i + 1 >= chars.length() ||
        chars[i + 1] == ' ' ||
        chars[i + 1] == '\t' ||
        chars[i + 1] == '\r'
      if followed {
        closing = i
        break
      }
    }
    name = name + c.to_string()
    i += 1
  }
  if closing < 0 || name == "" {
    return None
  }
  let name_chars = chars_of(name)
  let last = name_chars[name_chars.length() - 1]
  if last == ' ' || last == '\t' {
    return None
  }
  let mut body = ""
  let mut j = closing + 1
  while j < chars.length() {
    body = body + chars[j].to_string()
    j += 1
  }
  Some((name, body.trim().to_owned()))
}

///|
/// Parse reStructuredText field lists from top-level blocks.
///
/// Per docutils §2.5.5 Field Lists:
/// * a field list starts at a block boundary (document start or after a blank
///   line); a `:name: value` line immediately after a paragraph line stays part
///   of that paragraph rather than opening a new list;
/// * field bodies may continue on indented lines relative to the field marker,
///   including another indented paragraph after a blank line;
/// * an unindented line ends the field body (insufficient indentation: it is
///   not attributed to the field), and a blank line or next field ends the body;
/// * fields with the same top-level marker position form one field list.
pub fn parse_rst_field_lists(text : String) -> Array[RstFieldList] {
  let lines : Array[String] = []
  for view in text.split("\n") {
    lines.push(view.to_owned())
  }
  let out : Array[RstFieldList] = []
  let count = lines.length()
  let mut i = 0
  while i < count {
    if rst_blank(lines[i]) {
      i += 1
      continue
    }
    // A field list must begin at a block boundary: document start or after a
    // blank line. A marker line directly after a paragraph is paragraph text.
    if i > 0 && !rst_blank(lines[i - 1]) {
      i += 1
      continue
    }
    if rst_field_marker(lines[i]) is None {
      i += 1
      continue
    }
    let fields : Array[RstField] = []
    let mut cursor = i
    while cursor < count {
      match rst_field_marker(lines[cursor]) {
        None => break
        Some((name, inline)) => {
          let body_lines : Array[String] = []
          let mut body_len = 0
          if inline != "" {
            body_lines.push(inline)
            body_len += count_nonspace(inline)
          }
          let mut p = cursor + 1
          let mut pending_blank = false
          while p < count {
            if rst_blank(lines[p]) {
              pending_blank = true
              p += 1
              continue
            }
            if rst_indented(lines[p]) {
              if pending_blank && body_lines.length() > 0 {
                body_lines.push("")
              }
              pending_blank = false
              let content = lines[p].trim().to_owned()
              body_lines.push(content)
              body_len += count_nonspace(content)
              p += 1
              continue
            }
            break
          }
          fields.push({ name, body: body_lines.join("\n"), body_len, })
          // Skip blank lines between fields; if the next block starts with a
          // top-level field marker it is the next field of the same list.
          let mut q = p
          while q < count && rst_blank(lines[q]) {
            q += 1
          }
          if q < count && rst_field_marker(lines[q]) is Some(_) {
            cursor = q
            continue
          }
          cursor = q
          break
        }
      }
    }
    if fields.length() > 0 {
      out.push({ fields, })
    }
    i = if cursor > i { cursor } else { i + 1 }
  }
  out
}

///|
/// A parsed reStructuredText version directive
/// (`.. versionadded::`, `.. versionchanged::`, `.. deprecated::`).
pub struct RstVersionDirective {
  line : Int32
  name : String
  version : String
  brief : String
  paragraphs : Array[String]
}

///|
pub fn RstVersionDirective::line(self : RstVersionDirective) -> Int32 {
  self.line
}

///|
pub fn RstVersionDirective::name(self : RstVersionDirective) -> String {
  self.name
}

///|
pub fn RstVersionDirective::version(self : RstVersionDirective) -> String {
  self.version
}

///|
/// Explanation text given on the directive argument line after the version.
pub fn RstVersionDirective::brief(self : RstVersionDirective) -> String {
  self.brief
}

///|
/// Indented content block paragraphs (a directive body may contain several
/// paragraphs separated by blank lines).
pub fn RstVersionDirective::paragraphs(
  self : RstVersionDirective,
) -> Array[String] {
  self.paragraphs.copy()
}

///|
pub fn RstVersionDirective::body(self : RstVersionDirective) -> String {
  self.paragraphs.join("\n\n")
}

///|
/// Version annotations attached to one heading (0-based heading index, in the
/// same order as `parse_rst_sections`).
pub struct RstHeadingVersion {
  heading_index : Int32
  heading_title : String
  directives : Array[RstVersionDirective]
}

///|
pub fn RstHeadingVersion::heading_index(self : RstHeadingVersion) -> Int32 {
  self.heading_index
}

///|
pub fn RstHeadingVersion::heading_title(self : RstHeadingVersion) -> String {
  self.heading_title
}

///|
pub fn RstHeadingVersion::directives(
  self : RstHeadingVersion,
) -> Array[RstVersionDirective] {
  self.directives.copy()
}

///|
fn rst_directive_versions(
  self : RstHeadingVersion,
  directive_name : String,
) -> String? {
  let found : Array[String] = []
  for directive in self.directives {
    if directive.name == directive_name && directive.version != "" {
      found.push(directive.version)
    }
  }
  if found.is_empty() {
    None
  } else {
    Some(found.join(", "))
  }
}

///|
pub fn RstHeadingVersion::since(self : RstHeadingVersion) -> String? {
  rst_directive_versions(self, "versionadded")
}

///|
pub fn RstHeadingVersion::changed(self : RstHeadingVersion) -> String? {
  rst_directive_versions(self, "versionchanged")
}

///|
pub fn RstHeadingVersion::deprecated(self : RstHeadingVersion) -> String? {
  rst_directive_versions(self, "deprecated")
}

///|
/// Result of scanning a reStructuredText document for version directives.
/// Directives attach to the next heading (blank lines allowed between);
/// directives that find no owning heading are kept in `unassigned`.
pub struct RstDirectiveScan {
  annotations : Array[RstHeadingVersion]
  unassigned : Array[RstVersionDirective]
}

///|
pub fn RstDirectiveScan::annotations(
  self : RstDirectiveScan,
) -> Array[RstHeadingVersion] {
  self.annotations.copy()
}

///|
pub fn RstDirectiveScan::unassigned(
  self : RstDirectiveScan,
) -> Array[RstVersionDirective] {
  self.unassigned.copy()
}

///|
fn rst_directive_at(
  lines : Array[String],
  i : Int32,
) -> (RstVersionDirective, Int32)? {
  let line = lines[i]
  if rst_indented(line) || !line.has_prefix(".. ") {
    return None
  }
  let rest = line[3:].to_owned()
  match rest.split_once("::") {
    Some((name_view, arg_view)) => {
      let name = name_view.trim().to_owned()
      if name != "versionadded" &&
        name != "versionchanged" &&
        name != "deprecated" {
        return None
      }
      let arg = arg_view.trim().to_owned()
      let chars = chars_of(arg)
      let mut split = 0
      while split < chars.length() &&
            chars[split] != ' ' &&
            chars[split] != '\t' {
        split += 1
      }
      let mut version = ""
      for k in 0..<split {
        version = version + chars[k].to_string()
      }
      let mut brief = ""
      let mut k = split
      while k < chars.length() && (chars[k] == ' ' || chars[k] == '\t') {
        k += 1
      }
      for idx in k..<chars.length() {
        brief = brief + chars[idx].to_string()
      }
      let paragraphs : Array[String] = []
      let mut current : Array[String] = []
      let mut p = i + 1
      while p < lines.length() {
        if rst_blank(lines[p]) {
          if !current.is_empty() {
            paragraphs.push(current.join("\n"))
            current = []
          }
          p += 1
          continue
        }
        if rst_indented(lines[p]) {
          current.push(lines[p].trim().to_owned())
          p += 1
          continue
        }
        break
      }
      if !current.is_empty() {
        paragraphs.push(current.join("\n"))
      }
      Some(({ line: i + 1, name, version, brief, paragraphs, }, p))
    }
    None => None
  }
}

///|
/// Scan a reStructuredText document for `versionadded`, `versionchanged` and
/// `deprecated` directives. A directive attaches to the next heading (possibly
/// separated by blank lines); its indented content block is captured as
/// paragraphs and never parsed as body headings. Directives not followed by a
/// heading are returned in `unassigned` instead of being dropped.
pub fn parse_rst_version_directives(text : String) -> RstDirectiveScan {
  let lines : Array[String] = []
  for view in text.split("\n") {
    lines.push(view.to_owned())
  }
  let annotations : Array[RstHeadingVersion] = []
  let unassigned : Array[RstVersionDirective] = []
  let mut pending : Array[RstVersionDirective] = []
  let count = lines.length()
  let mut heading_index = 0
  let mut i = 0
  while i < count {
    match rst_heading_at(lines, i) {
      Some((_, title, consumed)) => {
        if !pending.is_empty() {
          annotations.push({
            heading_index,
            heading_title: title,
            directives: pending.copy(),
          })
          pending = []
        }
        heading_index += 1
        i += consumed
      }
      None =>
        match rst_directive_at(lines, i) {
          Some((directive, next)) => {
            pending.push(directive)
            i = next
          }
          None => {
            if !rst_blank(lines[i]) && !pending.is_empty() {
              for directive in pending {
                unassigned.push(directive)
              }
              pending = []
            }
            i += 1
          }
        }
    }
  }
  for directive in pending {
    unassigned.push(directive)
  }
  { annotations, unassigned, }
}
