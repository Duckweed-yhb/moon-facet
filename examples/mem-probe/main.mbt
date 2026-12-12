///|
/// Memory probe: fetch one document with an explicit byte cap and report only the
/// outcome, so the measurement belongs to the caller.
///
/// `scripts/measure_memory.py` serves bodies of a chosen size on localhost, runs
/// this program against them, and reads this process's peak working set from the
/// operating system. Nothing here self-reports memory: the numbers come from the
/// OS high-water mark, one fresh process per configuration.
///
/// Native only, and never part of CI: it is a measurement harness, not a gate.
async fn main {
  let args = @env.args()[1:]
  guard args is [url, cap_text, ..] else {
    println("usage: mem-probe <url> <max_bytes>")
    @env.exit(2)
    return
  }
  let cap : Int32 = @string.from_str(cap_text) catch {
    _ => {
      println("max_bytes must be an integer")
      @env.exit(2)
      return
    }
  }
  match @remote.fetch_text(url, timeout_ms=60_000, max_bytes=cap) {
    Ok(text) => println("ok chars=" + text.length().to_string())
    Err(e) => println("err " + e)
  }
}
