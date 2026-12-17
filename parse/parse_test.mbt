///|
/// parse 包单测：标题识别、层级、字数口径、空输入。
test "heading_level: 1 to 6 hashes" {
  assert_eq(@parse.heading_level("# a"), Some(1))
  assert_eq(@parse.heading_level("### abc"), Some(3))
  assert_eq(@parse.heading_level("###### x"), Some(6))
}

///|
test "heading_level: rejects non headings" {
  assert_eq(@parse.heading_level("####### seven"), None)
  assert_eq(@parse.heading_level("#no-space"), None)
  assert_eq(@parse.heading_level("plain text"), None)
  assert_eq(@parse.heading_level(""), None)
}

///|
test "heading_text: strips hashes and spaces" {
  assert_eq(@parse.heading_text("## 项目简介"), "项目简介")
  assert_eq(@parse.heading_text("#  A  B "), "A  B ")
}

///|
test "count_nonspace: ignores spaces and tabs" {
  assert_eq(@parse.count_nonspace("aa bb"), 4)
  assert_eq(@parse.count_nonspace("  \t"), 0)
}

///|
test "parse_sections: builds sections with body length" {
  let text = "# A\naa bb\n## B\nccc\n# C\n"
  let secs = @parse.parse_sections(text)
  assert_eq(secs.length(), 3)
  assert_eq(secs[0].level(), 1)
  assert_eq(secs[0].title(), "A")
  assert_eq(secs[0].body_len(), 4)
  assert_eq(secs[1].level(), 2)
  assert_eq(secs[1].title(), "B")
  assert_eq(secs[1].body_len(), 3)
  assert_eq(secs[2].title(), "C")
  assert_eq(secs[2].body_len(), 0)
}

///|
test "parse_sections: text before first heading is ignored" {
  let secs = @parse.parse_sections("intro line\n# A\nx")
  assert_eq(secs.length(), 1)
  assert_eq(secs[0].body_len(), 1)
}

///|
test "parse_sections: empty input yields no sections" {
  assert_eq(@parse.parse_sections("").length(), 0)
}

///|
/// reStructuredText 标题子集单测。
test "rst: underline-only headings map = and - to levels 1 and 2" {
  let text = "Title\n=====\nbody\nSubtitle\n---------\nmore"
  let secs = @parse.parse_rst_sections(text)
  assert_eq(secs.length(), 2)
  assert_eq(secs[0].level(), 1)
  assert_eq(secs[0].title(), "Title")
  assert_eq(secs[0].body_len(), 4)
  assert_eq(secs[1].level(), 2)
  assert_eq(secs[1].title(), "Subtitle")
  assert_eq(secs[1].body_len(), 4)
}

///|
test "rst: overline+underline headings are parsed and decorations are not body" {
  let text = "===============\nOverline title\n===============\nbody\n\n-------------\nSub overline\n-------------\n"
  let secs = @parse.parse_rst_sections(text)
  assert_eq(secs.length(), 2)
  assert_eq(secs[0].level(), 1)
  assert_eq(secs[0].title(), "Overline title")
  assert_eq(secs[0].body_len(), 4)
  assert_eq(secs[1].level(), 2)
  assert_eq(secs[1].title(), "Sub overline")
  assert_eq(secs[1].body_len(), 0)
}

///|
test "rst: underline shorter than title is rejected" {
  assert_eq(@parse.parse_rst_sections("Long title\n====\n").length(), 0)
  assert_eq(@parse.parse_rst_sections("Title\n===\n").length(), 0)
  assert_eq(@parse.parse_rst_sections("=====\nTitle\n====\n").length(), 0)
}

///|
test "rst: empty title is rejected" {
  assert_eq(@parse.parse_rst_sections("\n=====\n").length(), 0)
  assert_eq(@parse.parse_rst_sections("=====\n\n=====\n").length(), 0)
  assert_eq(@parse.parse_rst_sections("=====\n=====\n").length(), 0)
}

///|
test "rst: Chinese titles keep their text" {
  let secs = @parse.parse_rst_sections("账户安全\n========\n正文")
  assert_eq(secs.length(), 1)
  assert_eq(secs[0].level(), 1)
  assert_eq(secs[0].title(), "账户安全")
  assert_eq(secs[0].body_len(), 2)
}

///|
test "rst: marked Chinese heading keeps its annotation for shared normalization" {
  let text = "账户安全 {#account-security}\n==============================\n正文"
  let secs = @parse.parse_rst_sections(text)
  assert_eq(secs.length(), 1)
  assert_eq(secs[0].title(), "账户安全 {#account-security}")
  assert_eq(secs[0].body_len(), 2)
}

///|
test "rst: body length matches Markdown nonspace counting" {
  let secs = @parse.parse_rst_sections(
    "First\n=====\na bb\tc\n\nSecond\n------\n  x  \n",
  )
  assert_eq(secs.length(), 2)
  assert_eq(secs[0].body_len(), 4)
  assert_eq(secs[1].body_len(), 1)
}

///|
test "rst: unsupported heading adornments and malformed lines are ignored" {
  // `*` remains outside the heading-adornment subset; without blank lines it
  // is neither a heading underline nor a transition marker.
  assert_eq(@parse.parse_rst_sections("Title\n*****\n").length(), 0)
  assert_eq(@parse.parse_rst_sections("Title\n===---\n").length(), 0)
  let secs = @parse.parse_rst_sections("plain line\nTitle\n=====\n")
  assert_eq(secs.length(), 1)
  assert_eq(secs[0].title(), "Title")
}

///|
test "rst: longer underlines are accepted and title trailing whitespace is trimmed" {
  let secs = @parse.parse_rst_sections("Spaced Title  \n===============\nbody")
  assert_eq(secs.length(), 1)
  assert_eq(secs[0].title(), "Spaced Title")
  assert_eq(secs[0].body_len(), 4)
}

///|
test "rst: indented literal block examples are not headings" {
  let text = "Sections\n--------\n::\n\n   ========\n   Example\n   ========\n"
  let secs = @parse.parse_rst_sections(text)
  assert_eq(secs.length(), 1)
  assert_eq(secs[0].title(), "Sections")
}

///|
test "rst: tilde underline maps to level 3" {
  let secs = @parse.parse_rst_sections("Title\n~~~~~\nbody")
  assert_eq(secs.length(), 1)
  assert_eq(secs[0].level(), 3)
  assert_eq(secs[0].title(), "Title")
  assert_eq(secs[0].body_len(), 4)
}

///|
test "rst: caret underline maps to level 4" {
  let secs = @parse.parse_rst_sections("Title\n^^^^^\nbody")
  assert_eq(secs.length(), 1)
  assert_eq(secs[0].level(), 4)
  assert_eq(secs[0].title(), "Title")
  assert_eq(secs[0].body_len(), 4)
}

///|
test "rst: double-quote underline maps to level 5" {
  let secs = @parse.parse_rst_sections("Title\n\"\"\"\"\"\nbody")
  assert_eq(secs.length(), 1)
  assert_eq(secs[0].level(), 5)
  assert_eq(secs[0].title(), "Title")
  assert_eq(secs[0].body_len(), 4)
}

///|
test "rst: short underlines for tilde caret and double-quote are rejected" {
  assert_eq(@parse.parse_rst_sections("Long title\n~~~~\n").length(), 0)
  assert_eq(@parse.parse_rst_sections("Long title\n^^^^\n").length(), 0)
  assert_eq(@parse.parse_rst_sections("Long title\n\"\"\"\"\n").length(), 0)
}

///|
test "rst: mixed document maps all five levels and prefers overline+underline" {
  let text = "One\n===\nA\nTwo\n---\nB\nThree\n~~~~~\nC\nFour\n^^^^\nD\nFive\n\"\"\"\"\nE\n\n~~~~~~~~~\nOverlined\n~~~~~~~~~\nF\n"
  let secs = @parse.parse_rst_sections(text)
  assert_eq(secs.length(), 6)
  assert_eq(secs[0].level(), 1)
  assert_eq(secs[0].title(), "One")
  assert_eq(secs[0].body_len(), 1)
  assert_eq(secs[1].level(), 2)
  assert_eq(secs[1].title(), "Two")
  assert_eq(secs[2].level(), 3)
  assert_eq(secs[2].title(), "Three")
  assert_eq(secs[3].level(), 4)
  assert_eq(secs[3].title(), "Four")
  assert_eq(secs[4].level(), 5)
  assert_eq(secs[4].title(), "Five")
  assert_eq(secs[4].body_len(), 1)
  assert_eq(secs[5].level(), 3)
  assert_eq(secs[5].title(), "Overlined")
  assert_eq(secs[5].body_len(), 1)
}

///|
test "rst: transitions between paragraphs are structure, not body text" {
  let dashes = @parse.parse_rst_sections(
    "Title\n=====\nbody\n\n--------\n\nafter\n",
  )
  assert_eq(dashes.length(), 1)
  assert_eq(dashes[0].title(), "Title")
  assert_eq(dashes[0].body_len(), 9)
  let stars = @parse.parse_rst_sections(
    "Title\n=====\nbody\n\n*****\n\nafter\n",
  )
  assert_eq(stars.length(), 1)
  assert_eq(stars[0].body_len(), 9)
  let quoted = @parse.parse_rst_sections(
    "Title\n=====\nbody\n\n\"\"\"\"\n\nafter\n",
  )
  assert_eq(quoted.length(), 1)
  assert_eq(quoted[0].body_len(), 9)
}

///|
test "rst: transition boundaries reject short indented unseparated edge adjacent markers" {
  let short = @parse.parse_rst_sections("Title\n=====\nbody\n\n---\n\nafter\n")
  assert_eq(short.length(), 1)
  assert_eq(short[0].body_len(), 12)
  let indented = @parse.parse_rst_sections(
    "Title\n=====\nbody\n\n  --------\n\nafter\n",
  )
  assert_eq(indented.length(), 1)
  assert_eq(indented[0].body_len(), 17)
  let unseparated_before = @parse.parse_rst_sections(
    "Title\n=====\nbody\n********\n\nafter\n",
  )
  assert_eq(unseparated_before.length(), 1)
  assert_eq(unseparated_before[0].body_len(), 17)
  let unseparated_after = @parse.parse_rst_sections(
    "Title\n=====\nbody\n\n********\nafter\n",
  )
  assert_eq(unseparated_after.length(), 1)
  assert_eq(unseparated_after[0].body_len(), 17)
  let begins = @parse.parse_rst_sections("Title\n=====\n\n--------\n\nbody\n")
  assert_eq(begins.length(), 1)
  assert_eq(begins[0].body_len(), 12)
  let ends = @parse.parse_rst_sections("Title\n=====\nbody\n\n--------\n")
  assert_eq(ends.length(), 1)
  assert_eq(ends[0].body_len(), 12)
  let before_heading = @parse.parse_rst_sections(
    "Title\n=====\nbody\n\n--------\n\nNext\n----\n",
  )
  assert_eq(before_heading.length(), 2)
  assert_eq(before_heading[0].body_len(), 12)
  assert_eq(before_heading[1].title(), "Next")
  let adjacent = @parse.parse_rst_sections(
    "Title\n=====\nbody\n\n--------\n\n********\n\nafter\n",
  )
  assert_eq(adjacent.length(), 1)
  assert_eq(adjacent[0].body_len(), 25)
  let mixed = @parse.parse_rst_sections(
    "Title\n=====\nbody\n\n===---\n\nafter\n",
  )
  assert_eq(mixed.length(), 1)
  assert_eq(mixed[0].body_len(), 15)
}
