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
  assert_eq(topics[0].topic_id(), "good-id")
  assert_eq(topics[0].title(), "Good")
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
    @audit.TopicSpec::new("auth", "Authentication"),
    @audit.TopicSpec::new("backup", "Backup"),
  ]
  let delivered = [
    @audit.TopicSpec::new("auth", "登录认证"),
    @audit.TopicSpec::new("export", "数据导出"),
  ]
  let report = @audit.compare_inventory(
    "api-capabilities.json", required, "product-manifest.json", delivered,
  )
  assert_eq(report.required(), 2)
  assert_eq(report.covered(), 1)
  assert_true(report.to_text().contains("missing topic backup"))
  assert_true(report.to_text().contains("orphan topic export"))
}
