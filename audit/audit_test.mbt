///|
test "explicit topic ids survive heading rename and movement" {
  let source = "# Security {#security}\n## Backup {#backup}\n"
  let target = "# Operations\n## Backup and restore {#backup}\n## 安全设置 {#security}\n"
  let report = @audit.compare("user.md", source, "admin.md", target)
  assert_true(report.is_clean())
  assert_eq(report.required(), 2)
  assert_eq(report.covered(), 2)
}

///|
test "coverage reports missing duplicate and orphan topics" {
  let source = "# Login {#login}\n# Export {#export}\n"
  let target = "# Login {#login}\n## Again {#login}\n# Audit {#audit}\n"
  let report = @audit.compare("user.md", source, "admin.md", target)
  assert_false(report.is_clean())
  assert_eq(report.required(), 2)
  assert_eq(report.covered(), 1)
  let text = report.to_text()
  assert_true(text.contains("missing topic export"))
  assert_true(text.contains("duplicate topic login in admin.md"))
  assert_true(text.contains("orphan topic audit"))
}

///|
test "identical duplicate headings produce one duplicate issue" {
  let report = @audit.compare(
    "source.md", "# A {#a}\n", "target.md", "# A {#a}\n# A {#a}\n",
  )
  assert_eq(report.issues().length(), 1)
  assert_true(report.to_text().contains("duplicate topic a in target.md (2)"))
}

///|
test "plain and malformed annotations never become topic identities" {
  let topics = @audit.extract_topics(
    "a.md", "# Plain\n# Empty {#}\n# Bad {#has space}\n# Good {#good-id}\n",
  )
  assert_eq(topics.length(), 1)
  assert_eq(topics[0].topic_id, "good-id")
  assert_eq(topics[0].title, "Good")
}

///|
test "strict comparison rejects malformed annotations with document context" {
  let result = @audit.compare_checked(
    "source.md", "# Good {#good}\n", "zh.md", "# Bad {#has space}\n",
  )
  match result {
    Ok(_) => fail("expected malformed topic id to be rejected")
    Err(message) => {
      assert_true(message.contains("zh.md"))
      assert_true(message.contains("has space"))
    }
  }
}

///|
test "JSON report is stable and escapes document and title text" {
  let report = @audit.compare(
    "user\"guide.md", "# Export {#export}\n", "admin.md", "# Audit \\ log {#audit}\n",
  )
  let json = report.to_json()
  assert_true(json.has_prefix("{\"source\":\"user\\\"guide.md\""))
  assert_true(json.contains("\"required\":1,\"covered\":0,\"clean\":false"))
  assert_true(json.contains("\"kind\":\"missing\""))
  assert_true(json.contains("Audit \\\\ log"))
}

///|
test "explicit baseline suppresses only accepted topic ids" {
  let report = @audit.compare(
    "source.md", "# Export {#export}\n# Backup {#backup}\n", "target.md", "",
  )
  let filtered = report.suppress(["export"])
  assert_eq(report.issues().length(), 2)
  assert_eq(filtered.issues().length(), 1)
  assert_eq(filtered.issues()[0].topic_id(), "backup")
  assert_false(filtered.is_clean())
}

///|
test "baseline reports stale suppression ids" {
  let report = @audit.compare(
    "source.md", "# Export {#export}\n", "target.md", "",
  )
  let result = report.apply_baseline([
    "export", "already-fixed", "already-fixed",
  ])
  assert_true(result.report().is_clean())
  assert_eq(result.unused_topic_ids(), ["already-fixed"])
}

///|
test "format-independent inventories use the same deterministic audit core" {
  let required = [
    @audit.TopicSpec::new("auth", "Authentication").unwrap(),
    @audit.TopicSpec::new("backup", "Backup").unwrap(),
  ]
  let delivered = [
    @audit.TopicSpec::new("auth", "登录认证").unwrap(),
    @audit.TopicSpec::new("export", "数据导出").unwrap(),
  ]
  let report = @audit.compare_inventory(
    "api-capabilities.json", required, "product-manifest.json", delivered,
  )
  assert_eq(report.required(), 2)
  assert_eq(report.covered(), 1)
  assert_true(report.to_text().contains("missing topic backup"))
  assert_true(report.to_text().contains("orphan topic export"))
}

///|
test "portable inventory manifests are strict and format independent" {
  let topics = @audit.parse_inventory_manifest(
    "# required capabilities\nauth\tAuthentication\nbackup\t备份与恢复\n",
  ).unwrap()
  assert_eq(topics.length(), 2)
  let report = @audit.compare_inventory(
    "required.tsv",
    topics,
    "delivered.tsv",
    [@audit.TopicSpec::new("auth", "认证").unwrap()],
  )
  assert_true(report.to_text().contains("missing topic backup"))
  assert_true(@audit.parse_inventory_manifest("bad line") is Err(_))
  assert_true(@audit.parse_inventory_manifest("bad id\tTitle") is Err(_))
}

///|
test "SARIF report carries rule id topic id and artifact location" {
  let report = @audit.compare(
    "user.md", "# Login {#login}\n# Export {#export}\n", "admin.md", "# Login {#login}\n## Again {#login}\n# Audit {#audit}\n",
  )
  let sarif = report.to_sarif()
  assert_true(sarif.contains("\"version\":\"2.1.0\""))
  assert_true(sarif.contains("\"ruleId\":\"missing\""))
  assert_true(sarif.contains("\"ruleId\":\"duplicate\""))
  assert_true(sarif.contains("\"ruleId\":\"orphan\""))
  assert_true(sarif.contains("\"topic_id\":\"export\""))
  assert_true(sarif.contains("\"uri\":\"admin.md\""))
}

///|
test "JSON issues carry the owning document" {
  let report = @audit.compare(
    "user.md", "# Export {#export}\n", "admin.md", "# Audit {#audit}\n",
  )
  let json = report.to_json()
  assert_true(json.contains("\"document\":\"user.md\""))
  assert_true(json.contains("\"document\":\"admin.md\""))
}

///|
test "issues are sorted by category rank then topic id" {
  let source = "# B {#b}\n# A {#a}\n"
  let target = "# A {#a}\n# A {#a}\n# Z {#z}\n"
  let report = @audit.compare("src.md", source, "tgt.md", target)
  let issues = report.issues()
  assert_eq(issues.length(), 3)
  assert_eq(issues[0].kind(), "missing")
  assert_eq(issues[0].topic_id(), "b")
  assert_eq(issues[1].kind(), "duplicate")
  assert_eq(issues[1].topic_id(), "a")
  assert_eq(issues[2].kind(), "orphan")
  assert_eq(issues[2].topic_id(), "z")
}

///|
test "collection aggregates coverage across many target inventories" {
  let required = [
    @audit.TopicSpec::new("auth", "Authentication").unwrap(),
    @audit.TopicSpec::new("backup", "Backup").unwrap(),
    @audit.TopicSpec::new("export", "Export").unwrap(),
  ]
  let targets = [
    ("zh.tsv", [@audit.TopicSpec::new("auth", "认证").unwrap()]),
    (
      "en.tsv",
      [
        @audit.TopicSpec::new("auth", "登录").unwrap(),
        @audit.TopicSpec::new("backup", "备份").unwrap(),
      ],
    ),
  ]
  let collection = @audit.compare_collection("required.tsv", required, targets)
  assert_eq(collection.required(), 3)
  assert_eq(collection.target_count(), 2)
  assert_eq(collection.covered_in_all(), 1)
  assert_eq(collection.covered_in_any(), 2)
  assert_false(collection.is_clean())
  let groups = collection.issue_groups()
  assert_eq(groups.length(), 2)
  assert_eq(groups[0].0, "en.tsv")
  assert_eq(groups[1].0, "zh.tsv")
  let json = collection.to_json()
  assert_true(json.contains("\"covered_in_all\":1"))
  assert_true(json.contains("\"covered_in_any\":2"))
  assert_true(json.contains("\"document\":\"en.tsv\""))
}

///|
test "checked collection rejects empty required empty targets and duplicate names" {
  let spec = @audit.TopicSpec::new("auth", "Authentication").unwrap()
  assert_true(
    @audit.compare_collection_checked("r", [], [("a.tsv", [])]) is Err(_),
  )
  assert_true(@audit.compare_collection_checked("r", [spec], []) is Err(_))
  assert_true(
    @audit.compare_collection_checked("r", [spec], [
      ("a.tsv", []),
      ("a.tsv", []),
    ])
    is Err(_),
  )
  let ok = @audit.compare_collection_checked("r", [spec], [
    ("a.tsv", [spec]),
    ("b.tsv", [spec]),
  ]).unwrap()
  assert_true(ok.is_clean())
}

///|
test "checked inventory rejects empty and invalid programmatic inputs" {
  assert_true(
    @audit.compare_inventory_checked("source", [], "target", []) is Err(_),
  )
  assert_true(@audit.TopicSpec::new("bad id", "Title") is Err(_))
  assert_true(@audit.TopicSpec::new("valid-id", "  ") is Err(_))
  let report = @audit.compare_inventory_checked(
    "source",
    [@audit.TopicSpec::new("auth", "Authentication").unwrap()],
    "target",
    [@audit.TopicSpec::new("auth", "认证").unwrap()],
  ).unwrap()
  assert_true(report.is_clean())
}

///|
test "JSON capability list adapter parses ids and titles" {
  let text = "{\"capabilities\":[{\"id\":\"auth\",\"title\":\"Authentication\"},{\"id\":\"backup\",\"title\":\"备份\"}]}"
  let topics = @audit.parse_json_capability_list(text).unwrap()
  assert_eq(topics.length(), 2)
  let report = @audit.compare_inventory(
    "required.json",
    topics,
    "actual.json",
    [@audit.TopicSpec::new("auth", "认证").unwrap()],
  )
  assert_true(report.to_text().contains("missing topic backup"))
}

///|
test "JSON adapter fails closed on malformed shape" {
  assert_true(@audit.parse_json_capability_list("{not json") is Err(_))
  assert_true(@audit.parse_json_capability_list("[]") is Err(_))
  assert_true(
    @audit.parse_json_capability_list("{\"capabilities\":{}}") is Err(_),
  )
  assert_true(
    @audit.parse_json_capability_list(
      "{\"capabilities\":[{\"title\":\"Auth\"}]}",
    )
    is Err(_),
  )
  assert_true(
    @audit.parse_json_capability_list(
      "{\"capabilities\":[{\"id\":\"bad id\",\"title\":\"Auth\"}]}",
    )
    is Err(_),
  )
}

///|
test "lifecycle classifies new resolved and still open issues" {
  let required = [
    @audit.TopicSpec::new("auth", "Authentication").unwrap(),
    @audit.TopicSpec::new("backup", "Backup").unwrap(),
    @audit.TopicSpec::new("export", "Export").unwrap(),
  ]
  let prev = @audit.compare_inventory("required", required, "prev.tsv", [
    @audit.TopicSpec::new("auth", "认证").unwrap(),
  ])
  let curr = @audit.compare_inventory("required", required, "curr.tsv", [
    @audit.TopicSpec::new("auth", "登录").unwrap(),
    @audit.TopicSpec::new("export", "导出").unwrap(),
    @audit.TopicSpec::new("audit", "审计日志").unwrap(),
  ])
  let lifecycle = @audit.diff_reports(prev, curr, ["already-fixed"])
  assert_eq(lifecycle.covered_delta(), 1)
  assert_true(lifecycle.has_open())
  let states : Array[(String, String)] = []
  for entry in lifecycle.entries() {
    states.push((entry.topic_id(), entry.state().label()))
  }
  let find_state = fn(id : String) -> String? {
    for (topic_id, label) in states {
      if topic_id == id {
        return Some(label)
      }
    }
    None
  }
  assert_eq(find_state("backup").unwrap(), "still_open")
  assert_eq(find_state("export").unwrap(), "resolved")
  assert_eq(find_state("audit").unwrap(), "new")
  assert_eq(lifecycle.stale_suppressions(), ["already-fixed"])
  let json = lifecycle.to_json()
  assert_true(json.contains("\"state\":\"still_open\""))
  assert_true(json.contains("\"state\":\"resolved\""))
  assert_true(json.contains("\"state\":\"new\""))
}

///|
test "OpenAPI operations map to stable topic ids" {
  let text = "{\"openapi\":\"3.0.3\",\"paths\":{\"/users\":{\"get\":{\"operationId\":\"listUsers\",\"summary\":\"List users\"},\"post\":{\"summary\":\"Create user\"}},\"/users/{user_id}\":{\"get\":{\"operationId\":\"getUser\"}}}}"
  let topics = @audit.parse_api_spec_inventory(text).unwrap()
  assert_eq(topics.length(), 3)
  assert_eq(topics[0].topic_id, "get-users")
  assert_eq(topics[1].topic_id, "post-users")
  assert_eq(topics[2].topic_id, "get-users-param-user-id")
  assert_eq(topics[0].title, "List users")
  assert_eq(topics[1].title, "Create user")
  assert_eq(topics[2].title, "getUser")
  let report = @audit.compare_inventory(
    "required.openapi.json",
    topics,
    "delivered.openapi.json",
    [@audit.TopicSpec::new("get-users", "List users").unwrap()],
  )
  assert_true(report.to_text().contains("missing topic post-users"))
}

///|
test "OpenAPI root path maps to a stable root segment" {
  let text = "{\"openapi\":\"3.0.3\",\"paths\":{\"/\":{\"get\":{\"summary\":\"Root\"}}}}"
  let topics = @audit.parse_api_spec_inventory(text).unwrap()
  assert_eq(topics.length(), 1)
  assert_eq(topics[0].topic_id, "get-root")
}

///|
test "AsyncAPI channels map subscribe and publish to stable topic ids" {
  let text = "{\"asyncapi\":\"2.6.0\",\"channels\":{\"userEvents\":{\"subscribe\":{\"operationId\":\"onUserEvents\",\"summary\":\"Consume user events\"}},\"orders\":{\"publish\":{\"operationId\":\"placeOrder\"}}}}"
  let topics = @audit.parse_api_spec_inventory(text).unwrap()
  assert_eq(topics.length(), 2)
  assert_eq(topics[0].topic_id, "publish-orders")
  assert_eq(topics[1].topic_id, "subscribe-userevents")
  assert_eq(topics[0].title, "placeOrder")
  assert_eq(topics[1].title, "Consume user events")
}

///|
test "API spec adapter fails closed on malformed specifications" {
  assert_true(@audit.parse_api_spec_inventory("{bad") is Err(_))
  assert_true(@audit.parse_api_spec_inventory("{}") is Err(_))
  assert_true(@audit.parse_api_spec_inventory("[]") is Err(_))
  assert_true(@audit.parse_api_spec_inventory("{\"channels\":[]}") is Err(_))
  assert_true(
    @audit.parse_api_spec_inventory("{\"paths\":{\"/users\":[]}}") is Err(_),
  )
  assert_true(
    @audit.parse_api_spec_inventory("{\"paths\":{\"/users\":{\"tracex\":{}}}}")
    is Err(_),
  )
  assert_true(
    @audit.parse_api_spec_inventory(
      "{\"paths\":{\"/users/{bad id}\":{\"get\":{}}}}",
    )
    is Err(_),
  )
  assert_true(
    @audit.parse_api_spec_inventory(
      "{\"paths\":{\"/a\":{\"get\":{\"operationId\":\"dup\"}},\"/b\":{\"post\":{\"operationId\":\"dup\"}}}}",
    )
    is Err(_),
  )
}

///|
test "JSON dispatch recognizes API specs by shape" {
  let spec = "{\"paths\":{\"/health\":{\"get\":{\"summary\":\"Health check\"}}}}"
  let topics = @audit.parse_json_inventory(spec).unwrap()
  assert_eq(topics[0].topic_id, "get-health")
  let list = "{\"capabilities\":[{\"id\":\"auth\",\"title\":\"Authentication\"}]}"
  let plain = @audit.parse_json_inventory(list).unwrap()
  assert_eq(plain[0].topic_id, "auth")
}

///|
test "trend tracks per-topic first last and presence across releases" {
  let required = [
    @audit.TopicSpec::new("auth", "Authentication").unwrap(),
    @audit.TopicSpec::new("backup", "Backup").unwrap(),
    @audit.TopicSpec::new("export", "Export").unwrap(),
  ]
  let targets = [
    ("v1", [@audit.TopicSpec::new("auth", "认证").unwrap()]),
    (
      "v2",
      [
        @audit.TopicSpec::new("auth", "登录").unwrap(),
        @audit.TopicSpec::new("export", "导出").unwrap(),
      ],
    ),
    (
      "v3",
      [
        @audit.TopicSpec::new("auth", "认证").unwrap(),
        @audit.TopicSpec::new("backup", "备份").unwrap(),
        @audit.TopicSpec::new("export", "导出").unwrap(),
      ],
    ),
  ]
  let report = @audit.build_trend("required.tsv", required, targets)
  assert_eq(report.required(), 3)
  assert_eq(report.release_count(), 3)
  assert_false(report.is_clean())
  let entries = report.entries()
  assert_eq(entries.map(fn(e) { e.topic_id() }), ["auth", "backup", "export"])
  let find_entry = fn(wanted : String) -> @audit.TrendEntry {
    for entry in entries {
      if entry.topic_id() == wanted {
        return entry
      }
    }
    entries[0]
  }
  let auth = find_entry("auth")
  assert_eq(auth.first(), 0)
  assert_eq(auth.last(), 2)
  assert_eq(auth.covered_count(), 3)
  assert_eq(auth.present(), [true, true, true])
  let backup = find_entry("backup")
  assert_eq(backup.first(), 2)
  assert_eq(backup.last(), 2)
  assert_eq(backup.covered_count(), 1)
  assert_eq(backup.present(), [false, false, true])
  let export_entry = find_entry("export")
  assert_eq(export_entry.first(), 1)
  assert_eq(export_entry.last(), 2)
  assert_eq(export_entry.covered_count(), 2)
  assert_eq(export_entry.present(), [false, true, true])
  let releases = report.releases()
  assert_eq(releases.map(fn(r) { r.covered() }), [1, 2, 3])
  assert_eq(releases.map(fn(r) { r.clean() }), [false, false, true])
  let json = report.to_json()
  assert_true(json.contains("\"present\":[false,false,true]"))
}

///|
test "trend SARIF lists missing topics per release in deterministic order" {
  let required = [
    @audit.TopicSpec::new("auth", "Authentication").unwrap(),
    @audit.TopicSpec::new("backup", "Backup").unwrap(),
    @audit.TopicSpec::new("export", "Export").unwrap(),
  ]
  let targets = [
    ("v1", [@audit.TopicSpec::new("auth", "认证").unwrap()]),
    (
      "v2",
      [
        @audit.TopicSpec::new("auth", "登录").unwrap(),
        @audit.TopicSpec::new("export", "导出").unwrap(),
      ],
    ),
  ]
  let report = @audit.build_trend("required.tsv", required, targets)
  let sarif = report.to_sarif()
  assert_true(sarif.contains("\"version\":\"2.1.0\""))
  assert_true(sarif.contains("\"ruleId\":\"missing\""))
  assert_true(sarif.contains("\"topic_id\":\"backup\""))
  assert_true(sarif.contains("\"uri\":\"v1\""))
  let clean = @audit.build_trend("required.tsv", required, [
    ("v1", required.copy()),
  ])
  assert_true(clean.to_sarif().contains("\"results\":[]"))
}

///|
test "checked trend rejects empty inputs duplicate labels and invalid specs" {
  let spec = @audit.TopicSpec::new("auth", "Authentication").unwrap()
  assert_true(@audit.build_trend_checked("r", [], [("v1", [])]) is Err(_))
  assert_true(@audit.build_trend_checked("r", [spec], []) is Err(_))
  assert_true(
    @audit.build_trend_checked("r", [spec], [("v1", [spec]), ("v1", [spec])])
    is Err(_),
  )
  let ok = @audit.build_trend_checked("r", [spec], [
    ("v1", [spec]),
    ("v2", [spec]),
  ]).unwrap()
  assert_true(ok.is_clean())
}

///|
test "help snapshot parses commands and flags with stable ids" {
  let text = "moon-facet login --token TOKEN --help|--h\n" +
    "moon-facet logout --force\n"
  let topics = @audit.parse_help_snapshot_inventory(text).unwrap()
  assert_eq(topics.length(), 6)
  let ids = topics.map(fn(t) { t.topic_id })
  assert_true(ids.contains("cmd-login"))
  assert_true(ids.contains("login-token"))
  assert_true(ids.contains("login-help"))
  assert_true(ids.contains("login-h"))
  assert_true(ids.contains("cmd-logout"))
  assert_true(ids.contains("logout-force"))
}

///|
test "help snapshot fails closed on invalid input" {
  let cases = [
    "moon-facet\n", "moon-facet login --json\nmoon-facet login --json\n", "moon-facet login --json --json\n",
    "moon-facet login retry --json\n", "# only a comment\n", "<source> --json\n",
  ]
  for text in cases {
    assert_true(@audit.parse_help_snapshot_inventory(text) is Err(_))
  }
}

///|
test "trend SARIF carries missing duplicate and orphan findings" {
  let required = [
    @audit.TopicSpec::new("auth", "Authentication").unwrap(),
    @audit.TopicSpec::new("backup", "Backup").unwrap(),
    @audit.TopicSpec::new("export", "Export").unwrap(),
  ]
  let targets = [
    (
      "v1",
      [
        @audit.TopicSpec::new("auth", "登录").unwrap(),
        @audit.TopicSpec::new("auth", "登录重复").unwrap(),
      ],
    ),
    (
      "v2",
      [
        @audit.TopicSpec::new("backup", "备份").unwrap(),
        @audit.TopicSpec::new("audit", "审计日志").unwrap(),
      ],
    ),
  ]
  let report = @audit.build_trend("required.tsv", required, targets)
  let sarif = report.to_sarif()
  assert_true(sarif.contains("\"ruleId\":\"duplicate\""))
  assert_true(sarif.contains("\"kind\":\"duplicate\""))
  assert_true(sarif.contains("\"ruleId\":\"orphan\""))
  assert_true(sarif.contains("\"kind\":\"orphan\""))
  assert_true(sarif.contains("\"topic_id\":\"audit\""))
  assert_true(sarif.contains("\"topic_id\":\"auth\""))
  assert_true(sarif.contains("\"topic_id\":\"backup\""))
  assert_true(sarif.contains("\"topic_id\":\"export\""))
}

///|
test "resolved-only improvement does not fail the lifecycle gate" {
  let required = [
    @audit.TopicSpec::new("auth", "Authentication").unwrap(),
    @audit.TopicSpec::new("backup", "Backup").unwrap(),
  ]
  let prev = @audit.compare_inventory("required", required, "prev.tsv", [])
  let curr = @audit.compare_inventory("required", required, "curr.tsv", [
    @audit.TopicSpec::new("auth", "认证").unwrap(),
    @audit.TopicSpec::new("backup", "备份").unwrap(),
  ])
  let lifecycle = @audit.diff_reports(prev, curr, [])
  assert_false(lifecycle.has_open())
  assert_eq(lifecycle.covered_delta(), 2)
}

///|
test "internal $ref resolves to the referenced component" {
  let root = @json.parse("{\"components\":{\"pet\":{\"name\":\"Dog\"}}}")
  let node = @json.parse("{\"$ref\":\"#/components/pet\"}")
  let resolved = @audit.deref_node(
    root,
    "spec.json",
    [],
    fn(_) { Err("no external documents") },
    node,
  ).unwrap()
  match resolved {
    Object(members) =>
      match members.get("name") {
        Some(String(value)) => assert_eq(value, "Dog")
        _ => assert_true(false)
      }
    _ => assert_true(false)
  }
}

///|
test "cross-file relative $ref resolves through the loader" {
  let root = @json.parse("{}")
  let node = @json.parse("{\"$ref\":\"./common.json#/name\"}")
  let load = fn(_key : String) -> Result[@json.Json, String] {
    Ok(
      @json.parse("{\"name\":\"common\"}") catch {
        e => return Err(e.to_string())
      },
    )
  }
  let resolved = @audit.deref_node(root, "spec.json", [], load, node).unwrap()
  match resolved {
    String(value) => assert_eq(value, "common")
    _ => assert_true(false)
  }
}

///|
test "cyclic $ref returns the ref-cycle error code" {
  let root = @json.parse("{\"x\":{\"$ref\":\"#/x\"}}")
  let node = @json.parse("{\"$ref\":\"#/x\"}")
  match
    @audit.deref_node(
      root,
      "spec.json",
      [],
      fn(_) { Err("no external documents") },
      node,
    ) {
    Ok(_) => assert_true(false)
    Err(e) => {
      assert_eq(e.code(), @audit.REF_CYCLE)
      assert_true(e.to_string().contains("cyclic reference"))
    }
  }
}

///|
test "missing $ref target returns the ref-missing error code" {
  let root = @json.parse("{}")
  let node = @json.parse("{\"$ref\":\"#/missing/key\"}")
  match
    @audit.deref_node(
      root,
      "spec.json",
      [],
      fn(_) { Err("no external documents") },
      node,
    ) {
    Ok(_) => assert_true(false)
    Err(e) => assert_eq(e.code(), @audit.REF_MISSING)
  }
}

///|
test "non-string $ref returns the ref-invalid error code" {
  let root = @json.parse("{}")
  let node = @json.parse("{\"$ref\":5}")
  match
    @audit.deref_node(
      root,
      "spec.json",
      [],
      fn(_) { Err("no external documents") },
      node,
    ) {
    Ok(_) => assert_true(false)
    Err(e) => assert_eq(e.code(), @audit.REF_INVALID)
  }
}

///|
test "array index pointer selects the element" {
  let root = @json.parse("{\"tags\":[\"alpha\",\"beta\",\"gamma\"]}")
  let node = @json.parse("{\"$ref\":\"#/tags/1\"}")
  let resolved = @audit.deref_node(
    root,
    "spec.json",
    [],
    fn(_) { Err("no external documents") },
    node,
  ).unwrap()
  match resolved {
    String(value) => assert_eq(value, "beta")
    _ => assert_true(false)
  }
}

///|
test "out-of-bounds array index returns ref-missing" {
  let root = @json.parse("{\"tags\":[\"alpha\"]}")
  let node = @json.parse("{\"$ref\":\"#/tags/9\"}")
  match
    @audit.deref_node(
      root,
      "spec.json",
      [],
      fn(_) { Err("no external documents") },
      node,
    ) {
    Ok(_) => assert_true(false)
    Err(e) => assert_eq(e.code(), @audit.REF_MISSING)
  }
}

///|
test "non-numeric array segment returns ref-invalid" {
  let root = @json.parse("{\"tags\":[\"alpha\"]}")
  let node = @json.parse("{\"$ref\":\"#/tags/xyz\"}")
  match
    @audit.deref_node(
      root,
      "spec.json",
      [],
      fn(_) { Err("no external documents") },
      node,
    ) {
    Ok(_) => assert_true(false)
    Err(e) => assert_eq(e.code(), @audit.REF_INVALID)
  }
}

///|
test "array append marker dash returns ref-invalid" {
  let root = @json.parse("{\"tags\":[\"alpha\"]}")
  let node = @json.parse("{\"$ref\":\"#/tags/-\"}")
  match
    @audit.deref_node(
      root,
      "spec.json",
      [],
      fn(_) { Err("no external documents") },
      node,
    ) {
    Ok(_) => assert_true(false)
    Err(e) => assert_eq(e.code(), @audit.REF_INVALID)
  }
}

///|
test "leading-zero array index returns ref-invalid" {
  let root = @json.parse("{\"tags\":[\"alpha\",\"beta\"]}")
  let node = @json.parse("{\"$ref\":\"#/tags/01\"}")
  match
    @audit.deref_node(
      root,
      "spec.json",
      [],
      fn(_) { Err("no external documents") },
      node,
    ) {
    Ok(_) => assert_true(false)
    Err(e) => assert_eq(e.code(), @audit.REF_INVALID)
  }
}

///|
test "array index that overflows Int32 returns ref-invalid" {
  let root = @json.parse("{\"tags\":[\"alpha\"]}")
  let node = @json.parse("{\"$ref\":\"#/tags/99999999999\"}")
  match
    @audit.deref_node(
      root,
      "spec.json",
      [],
      fn(_) { Err("no external documents") },
      node,
    ) {
    Ok(_) => assert_true(false)
    Err(e) => assert_eq(e.code(), @audit.REF_INVALID)
  }
}

///|
test "array index zero selects the first element" {
  let root = @json.parse("{\"tags\":[\"alpha\",\"beta\"]}")
  let node = @json.parse("{\"$ref\":\"#/tags/0\"}")
  let resolved = @audit.deref_node(
    root,
    "spec.json",
    [],
    fn(_) { Err("no external documents") },
    node,
  ).unwrap()
  match resolved {
    String(value) => assert_eq(value, "alpha")
    _ => assert_true(false)
  }
}

///|
test "negative array index returns ref-invalid" {
  let root = @json.parse("{\"tags\":[\"alpha\"]}")
  let node = @json.parse("{\"$ref\":\"#/tags/-1\"}")
  match
    @audit.deref_node(
      root,
      "spec.json",
      [],
      fn(_) { Err("no external documents") },
      node,
    ) {
    Ok(_) => assert_true(false)
    Err(e) => assert_eq(e.code(), @audit.REF_INVALID)
  }
}

///|
test "cyclic reference through an array index returns ref-cycle" {
  let root = @json.parse("{\"items\":[{\"$ref\":\"#/items/0\"}]}")
  let node = @json.parse("{\"$ref\":\"#/items/0\"}")
  match
    @audit.deref_node(
      root,
      "spec.json",
      [],
      fn(_) { Err("no external documents") },
      node,
    ) {
    Ok(_) => assert_true(false)
    Err(e) => assert_eq(e.code(), @audit.REF_CYCLE)
  }
}

///|
test "JSON Pointer resolves an empty object member name" {
  let root = @json.parse("{\"\":{\"value\":\"root-empty\"}}")
  let node = @json.parse("{\"$ref\":\"#//value\"}")
  let resolved = @audit.deref_node(
    root,
    "spec.json",
    [],
    fn(_) { Err("no external documents") },
    node,
  ).unwrap()
  match resolved {
    String(value) => assert_eq(value, "root-empty")
    _ => assert_true(false)
  }
}

///|
test "JSON Pointer preserves a trailing empty member segment" {
  let root = @json.parse("{\"object\":{\"\":42}}")
  let node = @json.parse("{\"$ref\":\"#/object/\"}")
  let resolved = @audit.deref_node(
    root,
    "spec.json",
    [],
    fn(_) { Err("no external documents") },
    node,
  ).unwrap()
  assert_eq(resolved, @json.parse("42"))
}

///|
test "JSON Pointer fragment without leading slash is invalid" {
  let root = @json.parse("{\"object\":1}")
  let node = @json.parse("{\"$ref\":\"#object\"}")
  match
    @audit.deref_node(
      root,
      "spec.json",
      [],
      fn(_) { Err("no external documents") },
      node,
    ) {
    Ok(_) => assert_true(false)
    Err(e) => assert_eq(e.code(), @audit.REF_INVALID)
  }
}

///|
test "ref audit counts resolved and missing references" {
  let root = @json.parse(
    "{\"ok\":{\"$ref\":\"#/components/pet\"},\"bad\":{\"$ref\":\"#/nope\"},\"components\":{\"pet\":{\"type\":\"object\"}}}",
  )
  let audit = @audit.audit_refs(root, "spec.json", fn(_) {
    Err("no external documents")
  })
  assert_eq(audit.total(), 2)
  assert_eq(audit.resolved(), 1)
  let failures = audit.failures()
  assert_eq(failures.length(), 1)
  assert_eq(failures[0].0, @audit.REF_MISSING)
}

///|
test "petstore-shaped spec maps three operations and resolves internal refs" {
  let text = "{\"openapi\":\"3.0.0\",\"paths\":{\"/pets\":{\"get\":{\"summary\":\"List all pets\",\"operationId\":\"listPets\"},\"post\":{\"summary\":\"Create a pet\",\"operationId\":\"createPets\"}},\"/pets/{petId}\":{\"get\":{\"summary\":\"Info for a specific pet\",\"operationId\":\"showPetById\"}}},\"components\":{\"schemas\":{\"Pet\":{\"type\":\"object\"},\"Pets\":{\"type\":\"array\",\"items\":{\"$ref\":\"#/components/schemas/Pet\"}}}}}"
  let topics = @audit.parse_api_spec_inventory(text).unwrap()
  assert_eq(topics.length(), 3)
  assert_eq(topics[0].topic_id, "get-pets")
  assert_eq(topics[1].topic_id, "post-pets")
  assert_eq(topics[2].topic_id, "get-pets-param-petid")
  let root = @json.parse(text)
  let probe = @audit.audit_refs(root, "petstore.json", fn(_) {
    Err("no external documents")
  })
  assert_eq(probe.total(), 1)
  assert_eq(probe.resolved(), 1)
}

///|
test "API spec adapter follows an operation-level internal $ref" {
  let text = "{\"paths\":{\"/pets\":{\"get\":{\"$ref\":\"#/components/operations/list\"}}},\"components\":{\"operations\":{\"list\":{\"operationId\":\"listPets\",\"summary\":\"List pets\"}}}}"
  let topics = @audit.parse_api_spec_inventory(text).unwrap()
  assert_eq(topics.length(), 1)
  assert_eq(topics[0].topic_id, "get-pets")
  assert_eq(topics[0].title, "List pets")
}

///|
/// Relative `$ref` joining must keep the root of an absolute key. Before this was
/// pinned, `/home/runner/.../fleet-api.json` joined `./schemas/common.json` to
/// `home/runner/.../schemas/common.json`, which matched nothing on Linux while the
/// same code passed on Windows (`E:/...` keeps its drive segment). The CI failure
/// on that difference is why the case is a regression test now.
test "relative refs keep the root of an absolute base" {
  let spec =
    #|{"openapi":"3.1.0","paths":{"/backups":{"get":{"summary":"List","parameters":[{"$ref":"./schemas/common.json#/parameters/Limit"}],"responses":{"200":{"description":"ok"}}}}}}
  let root = @json.parse(spec) catch { _ => fail("fixture is not valid JSON") }
  let absolute_seen : Array[String] = []
  let absolute_loader = fn(key : String) -> Result[@json.Json, String] {
    absolute_seen.push(key)
    Err("probe")
  }
  let _ = @audit.parse_api_spec_levels(
    root,
    "/home/runner/work/moon-facet/moon-facet/examples/specs/fleet-api.json",
    absolute_loader,
    depth=@audit.SpecDepth::Schema,
  )
  assert_eq(absolute_seen, [
    "/home/runner/work/moon-facet/moon-facet/examples/specs/schemas/common.json",
  ])
  let drive_seen : Array[String] = []
  let drive_loader = fn(key : String) -> Result[@json.Json, String] {
    drive_seen.push(key)
    Err("probe")
  }
  let _ = @audit.parse_api_spec_levels(
    root,
    "E:/repo/examples/specs/fleet-api.json",
    drive_loader,
    depth=@audit.SpecDepth::Schema,
  )
  assert_eq(drive_seen, ["E:/repo/examples/specs/schemas/common.json"])
  let relative_seen : Array[String] = []
  let relative_loader = fn(key : String) -> Result[@json.Json, String] {
    relative_seen.push(key)
    Err("probe")
  }
  let _ = @audit.parse_api_spec_levels(
    root,
    "examples/specs/fleet-api.json",
    relative_loader,
    depth=@audit.SpecDepth::Schema,
  )
  assert_eq(relative_seen, ["examples/specs/schemas/common.json"])
} ///|
/// A path item / channel item may carry the structural keys its specification
/// allows next to the operations (`description`, path-level `parameters`,
/// `servers`, `bindings`). Those are skipped instead of being reported as an
/// unknown verb, so a real AsyncAPI channel with a description is readable; a key
/// that is genuinely unknown still fails closed.

///|
test "path-level structural keys are skipped, unknown keys fail closed" {
  let allowed =
    #|{"openapi":"3.1.0","paths":{"/pets":{"description":"Pet operations","summary":"Pets","servers":[{"url":"https://api.example.com"}],"parameters":[{"name":"trace","in":"query"}],"get":{"summary":"List pets"}}}}
  let topics = @audit.parse_api_spec_inventory(allowed).unwrap()
  assert_eq(topics.length(), 1)
  let asyncapi =
    #|{"asyncapi":"2.6.0","channels":{"orders/created":{"description":"Emitted on create","bindings":{},"subscribe":{"summary":"New order"}}}}
  let channel_topics = @audit.parse_api_spec_inventory(asyncapi).unwrap()
  assert_eq(channel_topics.length(), 1)
  let unknown =
    #|{"openapi":"3.1.0","paths":{"/pets":{"foo":{},"get":{"summary":"List pets"}}}}
  assert_true(@audit.parse_api_spec_inventory(unknown) is Err(_))
}

///|
test "path segments outside the id charset are percent-encoded and stable" {
  let text = "{\"openapi\":\"3.1.0\",\"paths\":{\"/applications/@me\":{\"get\":{\"summary\":\"Me\"}},\"/responses?beta=true\":{\"get\":{\"summary\":\"Beta\"}},\"/a%b\":{\"get\":{\"summary\":\"Percent\"}},\"/café\":{\"get\":{\"summary\":\"Cafe\"}}}}"
  let first = @audit.parse_api_spec_inventory(text).unwrap()
  let second = @audit.parse_api_spec_inventory(text).unwrap()
  let ids_first = first.map(fn(t) { t.topic_id })
  let ids_second = second.map(fn(t) { t.topic_id })
  assert_eq(ids_first, ids_second)
  let sorted = ids_first.copy()
  sorted.sort()
  assert_eq(sorted, [
    "get-a%25b", "get-caf%c3%a9", "get-applications-%40me", "get-responses%3fbeta%3dtrue",
  ])
}

///|
test "AsyncAPI channel names with in-segment parameters keep stable ids" {
  let text = "{\"asyncapi\":\"2.6.0\",\"channels\":{\"smartylighting.streetlights.1.0.event.{streetlightId}.lighting.measured\":{\"publish\":{\"summary\":\"Measured\"}},\"/events/{id}\":{\"subscribe\":{\"summary\":\"ById\"}}}}"
  let first = @audit.parse_api_spec_inventory(text).unwrap()
  let second = @audit.parse_api_spec_inventory(text).unwrap()
  let ids_first = first.map(fn(t) { t.topic_id })
  let ids_second = second.map(fn(t) { t.topic_id })
  assert_eq(ids_first, ids_second)
  let sorted = ids_first.copy()
  sorted.sort()
  assert_eq(sorted, [
    "subscribe-events-param-id", "publish-smartylighting.streetlights.1.0.event.%7bstreetlightid%7d.lighting.measured",
  ])
}

///|
test "reStructuredText headings share Markdown annotation normalization" {
  let md = @audit.extract_topics_checked(
    "guide.md", "# 账户安全 {#account-security}\n## Backup {#Backup_ID.1}\n",
  ).unwrap()
  let rst = @audit.extract_topics_rst_checked(
    "guide.rst", "账户安全 {#account-security}\n==============================\nBackup {#Backup_ID.1}\n-------------------------\n",
  ).unwrap()
  assert_eq(rst.length(), md.length())
  for i in 0..<md.length() {
    assert_eq(rst[i].topic_id(), md[i].topic_id())
    assert_eq(rst[i].title(), md[i].title())
    assert_eq(rst[i].level(), md[i].level())
    assert_eq(rst[i].document(), "guide.rst")
  }
  let compared = @audit.compare_rst_checked(
    "a.rst", "账户安全 {#account-security}\n==============================\n",
    "b.rst", "安全设置 {#account-security}\n==============================\n",
  ).unwrap()
  assert_true(compared.to_text().contains("1/1 topics covered"))
  assert_true(
    @audit.extract_topics_rst_checked(
      "bad.rst", "Title {#has space}\n==================\n",
    )
    is Err(_),
  )
}

///|
test "reStructuredText version directives populate optional inventory fields" {
  let manual =
    #|.. versionadded:: 1.2 Initial
    #|.. versionchanged:: 2.0 Reworked
    #|.. deprecated:: 3.0 Use other
    #|
    #|Backup {#backup}
    #|=================
  let topics = @audit.extract_topics_rst("manual.rst", manual)
  assert_eq(topics.length(), 1)
  assert_eq(topics[0].topic_id(), "backup")
  assert_eq(topics[0].since(), Some("1.2"))
  assert_eq(topics[0].changed(), Some("2.0"))
  assert_eq(topics[0].deprecated(), Some("3.0"))
  let report = @audit.compare_rst(
    "required.rst", "Backup {#backup}\n=================\n", "manual.rst", manual,
  )
  assert_eq(report.covered(), 1)
  assert_true(report.is_clean())
  let json = report.to_json()
  assert_true(json.contains("\"topic_id\":\"backup\""))
  assert_true(json.contains("\"since\":\"1.2\""))
  assert_true(json.contains("\"changed\":\"2.0\""))
  assert_true(json.contains("\"deprecated\":\"3.0\""))
  let text = report.to_text()
  assert_true(text.contains("since=1.2"))
  assert_true(text.contains("changed=2.0"))
  assert_true(text.contains("deprecated=3.0"))
  let plain = @audit.compare("a.md", "# A {#a}\n", "b.md", "# A {#a}\n").to_json()
  assert_false(plain.contains("\"topics\""))
}

///|
test "version metadata is accepted by optional TSV columns and JSON fields" {
  let tsv = @audit.parse_inventory_manifest(
    "backup\tBackup\t1.2\t2.0\t3.0\nplain\tPlain\n",
  ).unwrap()
  assert_eq(tsv.length(), 2)
  assert_eq(tsv[0].since(), Some("1.2"))
  assert_eq(tsv[0].changed(), Some("2.0"))
  assert_eq(tsv[0].deprecated(), Some("3.0"))
  assert_eq(tsv[1].since(), None)
  let list = @audit.parse_json_inventory(
    "{\"capabilities\":[{\"id\":\"backup\",\"title\":\"Backup\",\"since\":\"1.0\"}]}",
  ).unwrap()
  assert_eq(list[0].since(), Some("1.0"))
  assert_eq(list[0].changed(), None)
  assert_true(
    @audit.parse_json_inventory(
      "{\"capabilities\":[{\"id\":\"backup\",\"title\":\"Backup\",\"since\":1}]}",
    )
    is Err(_),
  )
  assert_true(
    @audit.parse_inventory_manifest("a\tA\t1\t2\t3\textra\n") is Err(_),
  )
}

///|
test "AsciiDoc headings share Markdown annotation normalization" {
  let md = @audit.extract_topics_checked(
    "guide.md", "# 账户安全 {#account-security}\n## Backup {#Backup_ID.1}\n",
  ).unwrap()
  let adoc = @audit.extract_topics_adoc_checked(
    "guide.adoc", "= 账户安全 {#account-security}\n== Backup {#Backup_ID.1}\n",
  ).unwrap()
  assert_eq(adoc.length(), md.length())
  for i in 0..<md.length() {
    assert_eq(adoc[i].topic_id(), md[i].topic_id())
    assert_eq(adoc[i].title(), md[i].title())
    assert_eq(adoc[i].level(), md[i].level())
    assert_eq(adoc[i].document(), "guide.adoc")
  }
  let compared = @audit.compare_adoc_checked(
    "a.adoc", "= 账户安全 {#account-security}\n", "b.adoc", "== 安全设置 {#account-security}\n",
  ).unwrap()
  assert_true(compared.to_text().contains("1/1 topics covered"))
  assert_true(
    @audit.extract_topics_adoc_checked("bad.adoc", "= Title {#has space}\n")
    is Err(_),
  )
}
