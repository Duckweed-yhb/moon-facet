///|
/// Adapter for a captured CLI `--help` snapshot. Each explicit command line
/// becomes one command topic, and each flag on that line becomes one flag
/// topic handed to the same comparison core used by the Markdown, TSV, JSON,
/// and API spec adapters.
///
/// Stable topic id rules, applied deterministically to every line:
///
/// ```text
/// command topic: cmd-<command>
/// flag topic:    <command>-<flag>
/// ```
///
/// - command and flag names are lowercased, `_` becomes `-`;
/// - `<placeholder>` tokens, uppercase placeholders and `...` are ignored;
/// - a `--flag|--alt` alternative token expands to one flag per alternative.
///
/// The parser fails closed: an empty command name, a duplicate command, a
/// duplicate flag on the same command, or any unrecognized bare token returns
/// an error instead of producing a clean report. No third-party parser is
/// involved.
pub fn parse_help_snapshot_inventory(
  text : String,
) -> Result[Array[TopicSpec], String] {
  let out : Array[TopicSpec] = []
  let seen_commands : Array[String] = []
  let mut line_number = 0
  for raw in text.split("\n") {
    line_number += 1
    let line = raw.trim().to_owned()
    if line == "" || line.has_prefix("#") || line == "usage:" {
      continue
    }
    let tokens : Array[String] = []
    for token in line.split(" ") {
      let trimmed = token.trim().to_owned()
      if trimmed != "" {
        tokens.push(trimmed)
      }
    }
    if tokens.is_empty() {
      continue
    }
    let mut start = 0
    if tokens[0] == "moon-facet" {
      start = 1
    }
    if start >= tokens.length() {
      return Err("line " + line_number.to_string() + ": empty command")
    }
    let command_raw = tokens[start]
    if command_raw.has_prefix("<") ||
      command_raw.has_prefix("--") ||
      command_raw.has_prefix("[") {
      return Err(
        "line " +
        line_number.to_string() +
        ": invalid command \"" +
        command_raw +
        "\"",
      )
    }
    let command = normalize_snapshot_word(command_raw)
    if command == "" {
      return Err("line " + line_number.to_string() + ": empty command name")
    }
    if contains_string(seen_commands, command) {
      return Err("duplicate command: " + command)
    }
    seen_commands.push(command)
    let command_id = "cmd-" + command
    match TopicSpec::new(command_id, line) {
      Err(e) => return Err("line " + line_number.to_string() + " command: " + e)
      Ok(spec) => out.push(spec)
    }
    let seen_flags : Array[String] = []
    for i in (start + 1)..<tokens.length() {
      let token = strip_snapshot_brackets(tokens[i])
      if token.has_prefix("<") && token.has_suffix(">") {
        continue
      }
      if token == "..." {
        continue
      }
      if is_placeholder_word(token) {
        continue
      }
      if token.has_prefix("--") {
        for alt in token.split("|") {
          let part = strip_snapshot_brackets(alt.trim().to_owned())
          if !part.has_prefix("--") {
            return Err(
              "line " +
              line_number.to_string() +
              ": invalid flag \"" +
              part +
              "\"",
            )
          }
          let flag = normalize_snapshot_word(drop_flag_prefix(part))
          if flag == "" {
            return Err("line " + line_number.to_string() + ": empty flag name")
          }
          let flag_id = command + "-" + flag
          if contains_string(seen_flags, flag_id) {
            return Err("duplicate flag: " + flag_id)
          }
          seen_flags.push(flag_id)
          let title = "--" + flag + " (" + command + ")"
          match TopicSpec::new(flag_id, title) {
            Err(e) =>
              return Err("line " + line_number.to_string() + " flag: " + e)
            Ok(spec) => out.push(spec)
          }
        }
      } else {
        return Err(
          "line " +
          line_number.to_string() +
          ": unrecognized token \"" +
          token +
          "\"",
        )
      }
    }
  }
  if out.is_empty() {
    return Err("help snapshot contains no command")
  }
  Ok(out)
}

///|
fn normalize_snapshot_word(word : String) -> String {
  let mut out = ""
  for c in word.to_lower() {
    out = out + (if c == '_' { "-" } else { c.to_string() })
  }
  out
}

///|
fn strip_snapshot_brackets(token : String) -> String {
  let chars = chars_of(token)
  let mut lo = 0
  let mut hi = chars.length()
  while lo < hi && chars[lo] == '[' {
    lo += 1
  }
  while hi > lo && chars[hi - 1] == ']' {
    hi -= 1
  }
  let mut out = ""
  for i in lo..<hi {
    out = out + chars[i].to_string()
  }
  out.trim().to_owned()
}

///|
fn drop_flag_prefix(flag : String) -> String {
  let chars : Array[Char] = []
  let mut skipped = 0
  for c in flag {
    if skipped < 2 && c == '-' {
      skipped += 1
    } else {
      chars.push(c)
    }
  }
  let mut out = ""
  for c in chars {
    out = out + c.to_string()
  }
  out
}

///|
fn is_placeholder_word(word : String) -> Bool {
  if word == "" {
    return false
  }
  for c in word {
    let is_upper = c >= 'A' && c <= 'Z'
    let is_digit = c >= '0' && c <= '9'
    if !is_upper && !is_digit && c != '-' && c != '_' {
      return false
    }
  }
  true
}
