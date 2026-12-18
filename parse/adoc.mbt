// parse/adoc.mbt — AsciiDoc 标题与属性行子集。
//
// 按 AsciiDoc Language 文档核对：
// - Section Titles and Levels：标题为顶格的 N 个 `=`（Asciidoctor 语义中
//   `=` 为 document title level 0、`==`–`======` 为 section level 1–5；本仓子集
//   按本轮口径把 `=` 数量直接映射为 level 1–6，与 Markdown/RST 共用同一套 level），
//   后接空格与标题文字；
//   `=` 后无空格、空标题、缩进或超过 6 个 `=` 均不算标题。
// - Attribute Entries / Attribute Entry Names and Values：属性行顶格，
//   形如 `:name: value` 或 `:name:`（布尔属性无值）；name 至少一个字符，
//   以字母/数字/下划线开头，只含字母/数字/下划线/连字符，不含空格与点；
//   结束冒号后必须为行尾或空格。属性行识别后跳过，不计入正文。
// - 其他 AsciiDoc 结构（列表、块、宏等）一律按正文处理，不猜语义。
// - 字数口径与 Markdown/RST 相同：非空白字符数（空格、制表符、回车不计）。

///|
fn adoc_indented(line : String) -> Bool {
  let chars = chars_of(line)
  chars.length() > 0 && (chars[0] == ' ' || chars[0] == '\t')
}

///|
fn adoc_heading(line : String) -> (Int32, String)? {
  if adoc_indented(line) {
    return None
  }
  let chars = chars_of(line)
  let mut count = 0
  while count < chars.length() && chars[count] == '=' {
    count += 1
  }
  if count == 0 || count > 6 || count >= chars.length() {
    return None
  }
  if chars[count] != ' ' {
    return None
  }
  let mut start = count + 1
  while start < chars.length() && (chars[start] == ' ' || chars[start] == '\t') {
    start += 1
  }
  let mut title = ""
  for i in start..<chars.length() {
    if chars[i] != '\r' {
      title = title + chars[i].to_string()
    }
  }
  let trimmed = title.trim().to_owned()
  if trimmed == "" {
    return None
  }
  Some((count, trimmed))
}

///|
fn adoc_word_char(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') ||
  (c >= 'A' && c <= 'Z') ||
  (c >= '0' && c <= '9') ||
  c == '_'
}

///|
fn adoc_attribute_entry(line : String) -> Bool {
  if adoc_indented(line) {
    return false
  }
  let chars = chars_of(line)
  if chars.length() < 3 || chars[0] != ':' {
    return false
  }
  if !adoc_word_char(chars[1]) {
    return false
  }
  let mut i = 1
  while i < chars.length() {
    let c = chars[i]
    if c == ':' {
      if i == 1 {
        return false
      }
      if i + 1 >= chars.length() {
        return true
      }
      let after = chars[i + 1]
      return after == ' ' || after == '\t' || after == '\r'
    }
    if !adoc_word_char(c) && c != '-' {
      return false
    }
    i += 1
  }
  false
}

///|
/// Parse AsciiDoc title and attribute-entry subset; other structures stay body
/// text. Attribute entries are skipped and never counted as body text.
pub fn parse_adoc_sections(text : String) -> Array[Section] {
  let out : Array[Section] = []
  let mut cur_level = 0
  let mut cur_title = ""
  let mut cur_len = 0
  let mut has_cur = false
  for view in text.split("\n") {
    let line = view.to_owned()
    match adoc_heading(line) {
      Some((level, title)) => {
        if has_cur {
          out.push({ level: cur_level, title: cur_title, body_len: cur_len, })
        }
        cur_level = level
        cur_title = title
        cur_len = 0
        has_cur = true
      }
      None =>
        if !adoc_attribute_entry(line) && has_cur {
          cur_len += count_nonspace(line)
        }
    }
  }
  if has_cur {
    out.push({ level: cur_level, title: cur_title, body_len: cur_len, })
  }
  out
}
