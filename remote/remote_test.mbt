///|
test "http scheme detection recognizes only http(s) document parts" {
  assert_true(@audit.is_http_ref("http://host/a.json"))
  assert_true(@audit.is_http_ref("https://host/a.json"))
  assert_false(@audit.is_http_ref("./a.json"))
  assert_false(@audit.is_http_ref("#/components/pet"))
  assert_false(@audit.is_http_ref("file:///tmp/a.json"))
}

///|
async test "unsupported scheme fails closed with remote-unsupported-scheme" {
  match @remote.fetch_json("ftp://host/a.json") {
    Err(e) => assert_true(e.contains(@audit.REMOTE_UNSUPPORTED_SCHEME))
    Ok(_) => assert_true(false)
  }
}

///|
test "public URL policy rejects local and private literal targets" {
  for
    url in [
      "http://localhost/a.json", "http://api.localhost/a.json", "http://127.0.0.1/a.json",
      "http://10.2.3.4/a.json", "http://172.16.0.1/a.json", "http://192.168.1.1/a.json",
      "http://169.254.1.1/a.json", "http://100.64.1.1/a.json", "http://[::1]/a.json",
    ] {
    match @remote.validate_public_url(url) {
      Err(e) => assert_true(e.contains(@audit.REMOTE_PRIVATE_ADDRESS))
      Ok(_) => fail("private target must be rejected: \{url}")
    }
  }
}

///|
test "public URL policy accepts public names and IPv4 literals" {
  assert_eq(@remote.validate_public_url("https://example.com/a.json"), Ok(()))
  assert_eq(@remote.validate_public_url("https://8.8.8.8/a.json"), Ok(()))
}

///|
async test "public fetch rejects loopback before opening a connection" {
  match @remote.fetch_json_public("http://127.0.0.1:1/a.json") {
    Err(e) => assert_true(e.contains(@audit.REMOTE_PRIVATE_ADDRESS))
    Ok(_) => fail("public fetch must reject loopback")
  }
}

///|
test "combined loader serves prefetched docs, replays failures, delegates locally" {
  let doc = @json.parse("{}")
  let local_doc = @json.parse("{\"k\":\"v\"}")
  let docs : Array[(String, @json.Json)] = [("http://host/s.json", doc)]
  let failures : Array[(String, String)] = [
    ("http://host/fail.json", @audit.REMOTE_UNREACHABLE + ": boom"),
  ]
  let local_loader = fn(key : String) -> Result[@json.Json, String] {
    let _ = key
    Ok(local_doc)
  }
  let loader = @remote.make_loader(docs, failures, local_loader)
  match loader("http://host/s.json") {
    Ok(_) => ()
    Err(_) => assert_true(false)
  }
  match loader("http://host/fail.json") {
    Err(e) => assert_true(e.contains("boom"))
    Ok(_) => assert_true(false)
  }
  match loader("http://host/never-prefetched.json") {
    Err(e) => assert_true(e.contains(@audit.REMOTE_UNREACHABLE))
    Ok(_) => assert_true(false)
  }
  match loader("common.json") {
    Ok(_) => ()
    Err(_) => assert_true(false)
  }
}

///|
#cfg(any(target="native", target="wasm"))
async test "prefetches two linked remote documents over a local HTTP server" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    let owner_url = "http://127.0.0.1:\{port}/owner.json"
    let pet_url = "http://127.0.0.1:\{port}/pet.json"
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => {
        match req.path {
          "/owner.json" => {
            conn.send_response(200, "OK")
            conn.text.write("{\"name\":\"Spot\"}")
            conn.end_response()
          }
          "/pet.json" => {
            conn.send_response(200, "OK")
            conn.text.write(
              "{\"name\":\"Dog\",\"$ref\":\"" + owner_url + "#/name\"}",
            )
            conn.end_response()
          }
          _ => {
            conn.send_response(404, "NotFound")
            conn.end_response()
          }
        }
      })
    }
    let root = @json.parse("{\"pet\":{\"$ref\":\"" + pet_url + "#/name\"}}")
    let result = @remote.prefetch_remote(root, timeout_ms=2000, max_bytes=65536)
    assert_eq(result.docs().length(), 2)
    assert_eq(result.failures().length(), 0)
  }
}

///|
#cfg(any(target="native", target="wasm"))
async test "remote failures keep their remote-* detail tags and do not abort the pass" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    let broken_url = "http://127.0.0.1:\{port}/broken.json"
    let missing_url = "http://127.0.0.1:\{port}/missing.json"
    let large_url = "http://127.0.0.1:\{port}/large.json"
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => {
        match req.path {
          "/broken.json" => {
            conn.send_response(200, "OK")
            conn.text.write("{not valid json")
            conn.end_response()
          }
          "/missing.json" => {
            conn.send_response(404, "NotFound")
            conn.end_response()
          }
          "/large.json" => {
            conn.send_response(200, "OK")
            conn.text.write("\"" + "x".repeat(64) + "\"")
            conn.end_response()
          }
          _ => {
            conn.send_response(404, "NotFound")
            conn.end_response()
          }
        }
      })
    }
    let root = @json.parse(
      "{\"a\":{\"$ref\":\"" +
      broken_url +
      "\"},\"b\":{\"$ref\":\"" +
      missing_url +
      "\"},\"c\":{\"$ref\":\"" +
      large_url +
      "\"}}",
    )
    let result = @remote.prefetch_remote(root, timeout_ms=2000, max_bytes=16)
    assert_eq(result.docs().length(), 0)
    let failures = result.failures()
    assert_eq(failures.length(), 3)
    let tags : Array[String] = []
    for (_, message) in failures {
      if message.contains(@audit.REMOTE_BAD_JSON) {
        tags.push(@audit.REMOTE_BAD_JSON)
      } else if message.contains(@audit.REMOTE_BAD_STATUS) {
        tags.push(@audit.REMOTE_BAD_STATUS)
      } else if message.contains(@audit.REMOTE_OVERSIZED) {
        tags.push(@audit.REMOTE_OVERSIZED)
      } else {
        tags.push("other")
      }
    }
    assert_true(contains_tag(tags, @audit.REMOTE_BAD_JSON))
    assert_true(contains_tag(tags, @audit.REMOTE_BAD_STATUS))
    assert_true(contains_tag(tags, @audit.REMOTE_OVERSIZED))
  }
}

///|
#cfg(any(target="native", target="wasm"))
async test "a host that cannot be reached returns an explicit remote-* code instead of skipping" {
  // On this Windows host a closed loopback port degrades as a timeout rather
  // than an immediate connection-refused raise; either way the failure must
  // surface as an explicit `remote-*` code, never as an empty document.
  match
    @remote.fetch_json("http://127.0.0.1:59999/nope.json", timeout_ms=1500) {
    Err(e) =>
      assert_true(
        e.contains(@audit.REMOTE_UNREACHABLE) ||
        e.contains(@audit.REMOTE_TIMEOUT),
      )
    Ok(_) => fail("expected a remote failure code")
  }
}

///|
#cfg(any(target="native", target="wasm"))
async test "bounded stream accepts small and exact-limit bodies, aborts oversized" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    let small_url = "http://127.0.0.1:\{port}/small.json"
    let exact_url = "http://127.0.0.1:\{port}/exact.json"
    let large_url = "http://127.0.0.1:\{port}/large.json"
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => {
        match req.path {
          "/small.json" => {
            conn.send_response(200, "OK")
            conn.text.write("{\"k\":\"v\"}")
            conn.end_response()
          }
          // `"xxxxx"` is exactly 7 bytes: two quotes plus five `x`.
          "/exact.json" => {
            conn.send_response(200, "OK")
            conn.text.write("\"xxxxx\"")
            conn.end_response()
          }
          "/large.json" => {
            conn.send_response(200, "OK")
            conn.text.write("\"" + "x".repeat(40) + "\"")
            conn.end_response()
          }
          _ => {
            conn.send_response(404, "NotFound")
            conn.end_response()
          }
        }
      })
    }
    match @remote.fetch_json(small_url, timeout_ms=2000, max_bytes=16) {
      Ok(_) => ()
      Err(e) => fail("small body must parse: \{e}")
    }
    match @remote.fetch_json(exact_url, timeout_ms=2000, max_bytes=7) {
      Ok(_) => ()
      Err(e) => fail("body at the exact limit must be accepted: \{e}")
    }
    match @remote.fetch_json(large_url, timeout_ms=2000, max_bytes=16) {
      Err(e) => assert_true(e.contains(@audit.REMOTE_OVERSIZED))
      Ok(_) => fail("body over the limit must be rejected as oversized")
    }
  }
}

///|
#cfg(any(target="native", target="wasm"))
async test "follows a single 302 redirect to the final document" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    let start_url = "http://127.0.0.1:\{port}/a.json"
    let final_url = "http://127.0.0.1:\{port}/b.json"
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => {
        match req.path {
          "/a.json" => {
            conn.send_response(302, "Found", extra_headers={
              "Location": final_url,
            })
            conn.end_response()
          }
          "/b.json" => {
            conn.send_response(200, "OK")
            conn.text.write("{\"k\":\"v\"}")
            conn.end_response()
          }
          _ => {
            conn.send_response(404, "NotFound")
            conn.end_response()
          }
        }
      })
    }
    match @remote.fetch_json(start_url, timeout_ms=2000, max_bytes=65536) {
      Ok(_) => ()
      Err(e) => fail("single 302 must be followed: \{e}")
    }
  }
}

///|
#cfg(any(target="native", target="wasm"))
async test "follows a two-hop 302 then 301 redirect chain" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    let c_url = "http://127.0.0.1:\{port}/c.json"
    let d_url = "http://127.0.0.1:\{port}/d.json"
    let e_url = "http://127.0.0.1:\{port}/e.json"
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => {
        match req.path {
          "/c.json" => {
            conn.send_response(302, "Found", extra_headers={ "Location": d_url })
            conn.end_response()
          }
          "/d.json" => {
            conn.send_response(301, "Moved", extra_headers={ "Location": e_url })
            conn.end_response()
          }
          "/e.json" => {
            conn.send_response(200, "OK")
            conn.text.write("{\"k\":\"v\"}")
            conn.end_response()
          }
          _ => {
            conn.send_response(404, "NotFound")
            conn.end_response()
          }
        }
      })
    }
    match @remote.fetch_json(c_url, timeout_ms=2000, max_bytes=65536) {
      Ok(_) => ()
      Err(e) => fail("two-hop chain must be followed: \{e}")
    }
  }
}

///|
#cfg(any(target="native", target="wasm"))
async test "rejects a redirect chain over the hop limit" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    let r1 = "http://127.0.0.1:\{port}/r1.json"
    let r2 = "http://127.0.0.1:\{port}/r2.json"
    let r3 = "http://127.0.0.1:\{port}/r3.json"
    let r4 = "http://127.0.0.1:\{port}/r4.json"
    let r5 = "http://127.0.0.1:\{port}/r5.json"
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => {
        match req.path {
          "/r1.json" => {
            conn.send_response(302, "Found", extra_headers={ "Location": r2 })
            conn.end_response()
          }
          "/r2.json" => {
            conn.send_response(302, "Found", extra_headers={ "Location": r3 })
            conn.end_response()
          }
          "/r3.json" => {
            conn.send_response(302, "Found", extra_headers={ "Location": r4 })
            conn.end_response()
          }
          "/r4.json" => {
            conn.send_response(302, "Found", extra_headers={ "Location": r5 })
            conn.end_response()
          }
          "/r5.json" => {
            conn.send_response(200, "OK")
            conn.text.write("{\"k\":\"v\"}")
            conn.end_response()
          }
          _ => {
            conn.send_response(404, "NotFound")
            conn.end_response()
          }
        }
      })
    }
    match @remote.fetch_json(r1, timeout_ms=2000, max_bytes=65536) {
      Err(e) => assert_true(e.contains(@audit.REMOTE_TOO_MANY_REDIRECTS))
      Ok(_) => fail("chain over the hop limit must be rejected")
    }
  }
}

///|
#cfg(any(target="native", target="wasm"))
async test "rejects a redirect cycle" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    let x_url = "http://127.0.0.1:\{port}/x.json"
    let y_url = "http://127.0.0.1:\{port}/y.json"
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => {
        match req.path {
          "/x.json" => {
            conn.send_response(302, "Found", extra_headers={ "Location": y_url })
            conn.end_response()
          }
          "/y.json" => {
            conn.send_response(302, "Found", extra_headers={ "Location": x_url })
            conn.end_response()
          }
          _ => {
            conn.send_response(404, "NotFound")
            conn.end_response()
          }
        }
      })
    }
    match @remote.fetch_json(x_url, timeout_ms=2000, max_bytes=65536) {
      Err(e) => assert_true(e.contains(@audit.REMOTE_TOO_MANY_REDIRECTS))
      Ok(_) => fail("redirect cycle must be rejected")
    }
  }
}

///|
#cfg(any(target="native", target="wasm"))
async test "rejects a Location that points at a non-HTTP scheme" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    let f_url = "http://127.0.0.1:\{port}/f.json"
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => {
        match req.path {
          "/f.json" => {
            conn.send_response(302, "Found", extra_headers={
              "Location": "ftp://example.com/a.json",
            })
            conn.end_response()
          }
          _ => {
            conn.send_response(404, "NotFound")
            conn.end_response()
          }
        }
      })
    }
    match @remote.fetch_json(f_url, timeout_ms=2000, max_bytes=65536) {
      Err(e) => assert_true(e.contains(@audit.REMOTE_UNSUPPORTED_SCHEME))
      Ok(_) => fail("non-HTTP redirect target must be rejected")
    }
  }
}

///|
#cfg(any(target="native", target="wasm"))
fn contains_tag(tags : Array[String], wanted : String) -> Bool {
  for tag in tags {
    if tag == wanted {
      return true
    }
  }
  false
}
