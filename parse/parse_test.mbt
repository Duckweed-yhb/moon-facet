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

///|
test "rst: field list parses a single field" {
  let text = "Title\n=====\n\n:Author: Alice\n"
  let lists = @parse.parse_rst_field_lists(text)
  assert_eq(lists.length(), 1)
  let fields = lists[0].fields()
  assert_eq(fields.length(), 1)
  assert_eq(fields[0].name(), "Author")
  assert_eq(fields[0].body(), "Alice")
  assert_eq(fields[0].body_len(), 5)
  let secs = @parse.parse_rst_sections(text)
  assert_eq(secs.length(), 1)
  assert_eq(secs[0].title(), "Title")
}

///|
test "rst: field list parses multiple fields with spaced names and empty bodies" {
  let text = ":Product Name: Atlas Vault\n:Version:\n:Status: beta\n"
  let lists = @parse.parse_rst_field_lists(text)
  assert_eq(lists.length(), 1)
  let fields = lists[0].fields()
  assert_eq(fields.length(), 3)
  assert_eq(fields[0].name(), "Product Name")
  assert_eq(fields[0].body(), "Atlas Vault")
  assert_eq(fields[0].body_len(), 10)
  assert_eq(fields[1].name(), "Version")
  assert_eq(fields[1].body(), "")
  assert_eq(fields[1].body_len(), 0)
  assert_eq(fields[2].name(), "Status")
  assert_eq(fields[2].body(), "beta")
  assert_eq(fields[2].body_len(), 4)
}

///|
test "rst: field body continuation lines and indented second paragraph stay in the field" {
  let text =
    #|:Description: first line
    #|   continuation line
    #|   :NotAField: stays in body
    #|
    #|   second paragraph
    #|:Next: value
  let lists = @parse.parse_rst_field_lists(text)
  assert_eq(lists.length(), 1)
  let fields = lists[0].fields()
  assert_eq(fields.length(), 2)
  assert_eq(fields[0].name(), "Description")
  assert_eq(
    fields[0].body(),
    "first line\ncontinuation line\n:NotAField: stays in body\n\nsecond paragraph",
  )
  assert_eq(fields[1].name(), "Next")
  assert_eq(fields[1].body(), "value")
}

///|
test "rst: field list boundaries reject malformed markers and unindented continuation" {
  assert_eq(@parse.parse_rst_field_lists("Field value\n").length(), 0)
  assert_eq(@parse.parse_rst_field_lists(":Field value\n").length(), 0)
  assert_eq(@parse.parse_rst_field_lists(":: value\n").length(), 0)
  assert_eq(@parse.parse_rst_field_lists(": : value\n").length(), 0)
  assert_eq(@parse.parse_rst_field_lists(":  : value\n").length(), 0)
  assert_eq(@parse.parse_rst_field_lists(":Field : value\n").length(), 0)
  assert_eq(@parse.parse_rst_field_lists(":Field:value\n").length(), 0)
  assert_eq(@parse.parse_rst_field_lists("  :Field: value\n").length(), 0)
  let lists = @parse.parse_rst_field_lists(
    ":Name: value\n  continuation\nnot indented\n",
  )
  assert_eq(lists.length(), 1)
  let fields = lists[0].fields()
  assert_eq(fields.length(), 1)
  assert_eq(fields[0].body(), "value\ncontinuation")
}

///|
test "rst: field lists require blank line boundaries and separate from paragraphs" {
  assert_eq(
    @parse.parse_rst_field_lists("Paragraph\n:Field: value\n").length(),
    0,
  )
  let lists = @parse.parse_rst_field_lists(
    "Paragraph\n\n:Field: value\n\nAfter\n",
  )
  assert_eq(lists.length(), 1)
  assert_eq(lists[0].fields().length(), 1)
  assert_eq(lists[0].fields()[0].body(), "value")
  let continued = @parse.parse_rst_field_lists(":Field: first\n\n   second\n")
  assert_eq(continued.length(), 1)
  assert_eq(continued[0].fields()[0].body(), "first\n\nsecond")
  let ended = @parse.parse_rst_field_lists(":Field: first\n\nsecond\n")
  assert_eq(ended.length(), 1)
  assert_eq(ended[0].fields()[0].body(), "first")
}

///|
test "rst: versionadded directive attaches to the next heading" {
  let text = ".. versionadded:: 1.2\n\nBackup {#backup}\n================\n"
  let scan = @parse.parse_rst_version_directives(text)
  assert_eq(scan.unassigned().length(), 0)
  let annotations = scan.annotations()
  assert_eq(annotations.length(), 1)
  assert_eq(annotations[0].heading_index(), 0)
  assert_eq(annotations[0].heading_title(), "Backup {#backup}")
  assert_eq(annotations[0].since(), Some("1.2"))
  assert_eq(annotations[0].changed(), None)
  assert_eq(annotations[0].deprecated(), None)
  let directives = annotations[0].directives()
  assert_eq(directives.length(), 1)
  assert_eq(directives[0].name(), "versionadded")
  assert_eq(directives[0].version(), "1.2")
  assert_eq(directives[0].line(), 1)
}

///|
test "rst: directive attaches across blank lines to the following heading" {
  let text =
    #|First {#first}
    #|===============
    #|
    #|.. versionchanged:: 2.0
    #|
    #|
    #|Second {#second}
    #|==================
  let scan = @parse.parse_rst_version_directives(text)
  assert_eq(scan.unassigned().length(), 0)
  let annotations = scan.annotations()
  assert_eq(annotations.length(), 1)
  assert_eq(annotations[0].heading_index(), 1)
  assert_eq(annotations[0].heading_title(), "Second {#second}")
  assert_eq(annotations[0].since(), None)
  assert_eq(annotations[0].changed(), Some("2.0"))
}

///|
test "rst: versionadded versionchanged deprecated combine on one heading" {
  let text =
    #|.. versionadded:: 1.0 Initial
    #|.. versionchanged:: 2.0 Reworked
    #|.. deprecated:: 3.0 Use other
    #|
    #|Feature {#feature}
    #|==================
  let scan = @parse.parse_rst_version_directives(text)
  assert_eq(scan.unassigned().length(), 0)
  let annotations = scan.annotations()
  assert_eq(annotations.length(), 1)
  assert_eq(annotations[0].since(), Some("1.0"))
  assert_eq(annotations[0].changed(), Some("2.0"))
  assert_eq(annotations[0].deprecated(), Some("3.0"))
  let directives = annotations[0].directives()
  assert_eq(directives.length(), 3)
  assert_eq(directives[0].brief(), "Initial")
  assert_eq(directives[1].brief(), "Reworked")
  assert_eq(directives[2].brief(), "Use other")
}

///|
test "rst: directive content block keeps paragraphs and is not parsed as headings" {
  let text =
    #|.. versionadded:: 1.5
    #|
    #|   First paragraph line one.
    #|   First paragraph line two.
    #|
    #|   Second paragraph.
    #|   Fake heading
    #|   ============
    #|
    #|Title {#title}
    #|==============
  let scan = @parse.parse_rst_version_directives(text)
  assert_eq(scan.annotations().length(), 1)
  let directives = scan.annotations()[0].directives()
  assert_eq(directives.length(), 1)
  assert_eq(directives[0].paragraphs().length(), 2)
  assert_eq(
    directives[0].paragraphs()[0],
    "First paragraph line one.\nFirst paragraph line two.",
  )
  assert_eq(
    directives[0].paragraphs()[1],
    "Second paragraph.\nFake heading\n============",
  )
  assert_eq(
    directives[0].body(),
    "First paragraph line one.\nFirst paragraph line two.\n\nSecond paragraph.\nFake heading\n============",
  )
  let sections = @parse.parse_rst_sections(text)
  assert_eq(sections.length(), 1)
  assert_eq(sections[0].title(), "Title {#title}")
}

///|
test "rst: directives with no following heading are recorded as unassigned" {
  let text =
    #|Title
    #|=====
    #|body
    #|
    #|.. versionadded:: 1.0
    #|
    #|   Orphan note.
  let scan = @parse.parse_rst_version_directives(text)
  assert_eq(scan.annotations().length(), 0)
  let unassigned = scan.unassigned()
  assert_eq(unassigned.length(), 1)
  assert_eq(unassigned[0].name(), "versionadded")
  assert_eq(unassigned[0].version(), "1.0")
  assert_eq(unassigned[0].paragraphs(), ["Orphan note."])
  assert_eq(unassigned[0].line(), 5)
  let interrupted = @parse.parse_rst_version_directives(
    ".. versionchanged:: 2.1\n\nParagraph\n\nTitle\n=====\n",
  )
  assert_eq(interrupted.annotations().length(), 0)
  assert_eq(interrupted.unassigned().length(), 1)
  assert_eq(interrupted.unassigned()[0].name(), "versionchanged")
  assert_eq(interrupted.unassigned()[0].version(), "2.1")
}

///|
test "adoc: multi-level titles map equals count to levels" {
  let text = "= One\na\n== Two\nbb\n=== Three\nccc\n==== Four\n===== Five\n====== Six\n"
  let sections = @parse.parse_adoc_sections(text)
  assert_eq(sections.length(), 6)
  assert_eq(sections[0].level(), 1)
  assert_eq(sections[0].title(), "One")
  assert_eq(sections[0].body_len(), 1)
  assert_eq(sections[1].level(), 2)
  assert_eq(sections[1].title(), "Two")
  assert_eq(sections[1].body_len(), 2)
  assert_eq(sections[2].level(), 3)
  assert_eq(sections[2].title(), "Three")
  assert_eq(sections[2].body_len(), 3)
  assert_eq(sections[3].level(), 4)
  assert_eq(sections[3].title(), "Four")
  assert_eq(sections[4].level(), 5)
  assert_eq(sections[4].title(), "Five")
  assert_eq(sections[5].level(), 6)
  assert_eq(sections[5].title(), "Six")
}

///|
test "adoc: heading requires equals then space and title" {
  assert_eq(@parse.parse_adoc_sections("=One\n").length(), 0)
  assert_eq(@parse.parse_adoc_sections("== \n").length(), 0)
  assert_eq(@parse.parse_adoc_sections(" = Indented\n").length(), 0)
  assert_eq(@parse.parse_adoc_sections("======= Too deep\n").length(), 0)
  let sections = @parse.parse_adoc_sections("= Good\nbody\n=NoSpace\n")
  assert_eq(sections.length(), 1)
  assert_eq(sections[0].title(), "Good")
  assert_eq(sections[0].body_len(), 12)
}

///|
test "adoc: attribute entries are skipped and do not disturb headings" {
  let text =
    #|:toc:
    #|:description: Atlas Vault
    #|
    #|= Manual
    #|text
    #|:revnumber: 0.8.6
    #|
    #|== 账户安全 {#account-security}
    #|body
  let sections = @parse.parse_adoc_sections(text)
  assert_eq(sections.length(), 2)
  assert_eq(sections[0].level(), 1)
  assert_eq(sections[0].title(), "Manual")
  assert_eq(sections[0].body_len(), 4)
  assert_eq(sections[1].level(), 2)
  assert_eq(sections[1].title(), "账户安全 {#account-security}")
  assert_eq(sections[1].body_len(), 4)
}

///|
test "adoc: attribute entries at document start and middle; malformed ones stay body" {
  let start_only = @parse.parse_adoc_sections(
    ":author: team\n\n= Title\nbody\n",
  )
  assert_eq(start_only.length(), 1)
  assert_eq(start_only[0].title(), "Title")
  assert_eq(start_only[0].body_len(), 4)
  let middle = @parse.parse_adoc_sections(
    "= T\nbefore\n:flag:\n:version: 1.0\nafter\n",
  )
  assert_eq(middle.length(), 1)
  assert_eq(middle[0].body_len(), 11)
  let malformed = @parse.parse_adoc_sections(
    "= T\n:bad name: v\n:nocolon\n:dot.name: v\n",
  )
  assert_eq(malformed.length(), 1)
  assert_eq(malformed[0].body_len(), 29)
}

///|
test "adoc: other asciidoc structures stay body text and do not become headings" {
  let text =
    #|= Title
    #|* item
    #|[source,text]
    #|----
    #|plain text
    #|----
    #|link:https://example.org[link]
    #|= Another {#another}
  let sections = @parse.parse_adoc_sections(text)
  assert_eq(sections.length(), 2)
  assert_eq(sections[0].level(), 1)
  assert_eq(sections[0].title(), "Title")
  assert_true(sections[0].body_len() > 0)
  assert_eq(sections[1].level(), 1)
  assert_eq(sections[1].title(), "Another {#another}")
}
