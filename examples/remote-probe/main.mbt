///|
/// 逐个抓取公开端点并打印归类结果。每行：状态、URL、明细。
/// 明细来自 `fetch_json` 的错误消息（含 `remote-*` 标签与 HTTP 状态码）；
/// 成功时打印解析后 JSON 的文本长度，不代表原始响应字节数。
/// 第三个字段为单次抓取超时（毫秒）：大响应给更长预算，避免慢下载先触发超时。
async fn main {
  let cap = 1_048_576
  let endpoints : Array[(String, Int32)] = [
    ("https://jsonplaceholder.typicode.com/todos/1", 15000),
    ("https://jsonplaceholder.typicode.com/todos/999999", 15000),
    ("http://api.github.com", 15000),
    ("http://jsonplaceholder.typicode.com/todos/1", 15000),
    (
      "https://raw.githubusercontent.com/github/rest-api-description/main/descriptions/ghes-3.16/ghes-3.16.json",
      90000,
    ),
  ]
  for (url, timeout) in endpoints {
    match @remote.fetch_json(url, timeout_ms=timeout, max_bytes=cap) {
      Ok(doc) =>
        println(
          "OK\t" + url + "\tjson-chars=" + doc.stringify().length().to_string(),
        )
      Err(e) => println("ERR\t" + url + "\t" + e)
    }
  }
}
