// parse/rst.mbt — 从 reStructuredText 文本抽出标题子集与每节字数。
//
// 只支持两种标题形式：
// 1. underline-only：标题行 + 全 `=`/`-`/`~`/`^`/`"` 的下划线行；
// 2. overline+underline：上、下两条同字符装饰线夹住标题行。
// 装饰字符按 reStructuredText 常用顺序映射：`=` 1 级、`-` 2 级、`~` 3 级、`^` 4 级、`"` 5 级。
// 下划线/上划线长度必须不少于标题行字符数；空标题不算标题；其他装饰字符忽略。
// 标题行与装饰线必须顶格（缩进的 literal block 示例不算标题）。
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
          cur_len += count_nonspace(lines[i])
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
