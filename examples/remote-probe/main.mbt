///|
/// 公网与本地受控端点探针（证据采集用，不是 CI 测试）。
///
/// 运行前提（本地负路径）：
/// 1. `python examples/remote-probe/local-certs/make_certs.py` 生成证书材料；
/// 2. `python examples/remote-probe/local-certs/server.py` 保持运行；
/// 3. `moon run examples/remote-probe --target native`。
///
/// 分两组：
/// - A 组走 `remote.fetch_json`，即包内默认的 `SystemRoot` 校验策略；
/// - B 组直连 core `ClientConnection`，用 `CustomPemFile` 显式信任测试 CA，
///   用于把“链受信后仍需主机名/有效期通过”这两条单独隔离出来。
///
/// 两组都没有使用 `NoVerification`，也没有跳过主机名校验。探针不重复实现
/// HTTP/TLS 逻辑，只记录归类结果；CI 不运行本程序。
async fn main {
  let cap = 1_048_576
  let ca_pem = ca_pem_path()

  println("== A. fetch_json（remote 包，默认 SystemRoot）==")
  let group_a : Array[(String, Int32)] = [
    ("https://jsonplaceholder.typicode.com/todos/1", 15000),
    ("https://jsonplaceholder.typicode.com/todos/999999", 15000),
    ("http://api.github.com", 15000),
    ("http://jsonplaceholder.typicode.com/todos/1", 15000),
    ("https://127.0.0.1:18441/ok", 5000),
    ("https://127.0.0.1:18442/ok", 5000),
    ("https://127.0.0.1:18443/ok", 5000),
    ("https://127.0.0.1:18444/ok", 5000),
    ("http://127.0.0.1:18080/ok", 5000),
    ("http://127.0.0.1:18080/500", 5000),
  ]
  for (url, timeout) in group_a {
    match @remote.fetch_json(url, timeout_ms=timeout, max_bytes=cap) {
      Ok(doc) =>
        println(
          "OK\t" + url + "\tjson-chars=" + doc.stringify().length().to_string(),
        )
      Err(e) => println("ERR\t" + url + "\t" + e)
    }
  }

  println("== C. 10 MiB 公网大响应（边读边判上限复测）==")
  let big_url = "https://raw.githubusercontent.com/github/rest-api-description/main/descriptions/ghes-3.16/ghes-3.16.json"
  let t0 = @async.now()
  match @remote.fetch_json(big_url, timeout_ms=30000, max_bytes=cap) {
    Ok(doc) =>
      println(
        "OK\t" +
        big_url +
        "\tjson-chars=" +
        doc.stringify().length().to_string() +
        "\tms=" +
        (@async.now() - t0).to_string(),
      )
    Err(e) =>
      println(
        "ERR\t" + big_url + "\t" + e + "\tms=" + (@async.now() - t0).to_string(),
      )
  }

  println("== B. 直连 core，trust=CustomPemFile(测试 CA) ==")
  println("ca-pem\t" + ca_pem)
  let group_b : Array[(String, String)] = [
    ("https://127.0.0.1:18441", "/ok"),
    ("https://127.0.0.1:18442", "/ok"),
    ("https://127.0.0.1:18443", "/ok"),
    ("https://127.0.0.1:18444", "/ok"),
  ]
  for (root, path) in group_b {
    let url = root + path
    match direct_with_ca(root, path, ca_pem) {
      Ok(report) => println("OK\t" + url + "\t" + report)
      Err(e) => println("ERR\t" + url + "\t" + e)
    }
  }
}

///|
/// 测试 CA PEM 路径：优先环境变量 `MOON_FACET_TEST_CA`，否则按工作目录
/// 拼探针内相对路径。仅 B 组的 `CustomPemFile` 使用；A 组不读取任何本地根。
fn ca_pem_path() -> String {
  match @env.get_env_var("MOON_FACET_TEST_CA") {
    Some(p) => p
    None =>
      match @env.current_dir() {
        Some(dir) => dir + "/examples/remote-probe/local-certs/generated/ca.pem"
        None => "examples/remote-probe/local-certs/generated/ca.pem"
      }
  }
}

///|
/// 用指定根证书直连 core 客户端完成一次 GET；握手或请求失败时返回错误文本。
/// 这里刻意不使用 `NoVerification`，主机名校验由 core 按 `host` 参数执行。
async fn direct_with_ca(
  uri : String,
  path : String,
  ca_pem : String,
) -> Result[String, String] {
  let conn = @http.ClientConnection::ClientConnection(
    uri,
    trust=@tls.CustomPemFile(ca_pem),
  ) catch {
    e => return Err(@debug.to_string(e))
  }
  defer conn.close()
  conn.request(@http.Get, path)
  let header = conn.end_request() catch { e => return Err(@debug.to_string(e)) }
  let body = conn.read_all() catch { e => return Err(@debug.to_string(e)) }
  Ok("code=" + header.code.to_string() + " bytes=" + body.length().to_string())
}
