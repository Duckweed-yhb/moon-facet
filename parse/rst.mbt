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
