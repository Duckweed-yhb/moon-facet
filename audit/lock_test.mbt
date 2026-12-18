///|
fn lock_spec(id : String, title : String) -> @audit.TopicSpec {
  @audit.TopicSpec::new(id, title).unwrap()
}

///|
test "lock encoding is deterministic, sorted and portable" {
  let topics_a = [lock_spec("beta", "Beta"), lock_spec("alpha", "Alpha")]
  let topics_b = [lock_spec("alpha", "Alpha"), lock_spec("beta", "Beta")]
  let content = "alpha\tAlpha\nbeta\tBeta\n"
  let first = @audit.build_topic_lock(
    "C:\\checkout\\secret\\required.topics.tsv", content, topics_a,
  ).unwrap()
  let second = @audit.build_topic_lock("required.topics.tsv", content, topics_b).unwrap()
  let bytes_a = @audit.encode_topic_lock(first)
  let bytes_b = @audit.encode_topic_lock(second)
  assert_eq(bytes_a, bytes_b)
  assert_true(!bytes_a.has_prefix("\u{FEFF}"))
  assert_true(bytes_a.has_prefix("{\n"))
  assert_true(bytes_a.has_suffix("\n"))
  assert_true(!bytes_a.contains("\r"))
  assert_true(!bytes_a.contains("checkout"))
  assert_true(!bytes_a.contains("secret"))
  assert_true(!bytes_a.contains("2026"))
  assert_eq(first.lockfile_version(), 1)
  assert_eq(first.hash_algorithm_version(), "fnv1a-64-v1")
  assert_eq(first.content_hash(), @audit.lock_content_hash(content))
  assert_eq(first.topics().length(), 2)
  assert_eq(first.topics()[0].id(), "alpha")
  assert_eq(first.topics()[1].id(), "beta")
  assert_eq(first.topics()[0].source(), "required.topics.tsv")
  assert_true(first.topics()[0].required())
  let alpha_at = bytes_a.find("alpha").unwrap()
  let beta_at = bytes_a.find("beta").unwrap()
  assert_true(alpha_at < beta_at)
  // Round trip: parsing and re-encoding converges to the same bytes.
  let parsed = @audit.parse_topic_lock(bytes_a).unwrap()
  assert_eq(@audit.encode_topic_lock(parsed), bytes_a)
  // FNV-1a 64-bit reference vectors over explicit UTF-8 bytes.
  assert_eq(@audit.lock_content_hash(""), "cbf29ce484222325")
  assert_eq(@audit.lock_content_hash("a"), "af63dc4c8601ec8c")
  assert_eq(@audit.lock_content_hash("hello"), "a430d84680aabd0b")
  assert_eq(@audit.lock_content_hash("账户安全"), "bade394adedd8d80")
  assert_eq(
    @audit.lock_content_hash("alpha\r\nbeta\r\n"),
    @audit.lock_content_hash("alpha\nbeta\n"),
  )
  // Source labels never keep directory or drive components.
  assert_eq(
    @audit.normalize_lock_source(
      "https://example.invalid/docs/required.topics.tsv?v=1",
    ).unwrap(),
    "required.topics.tsv",
  )
  assert_eq(
    @audit.normalize_lock_source("/home/user/project/required.topics.tsv").unwrap(),
    "required.topics.tsv",
  )
}

///|
test "lock parse rejects bad JSON and missing or malformed fields" {
  let valid = "{\n" +
    "  \"lockfileVersion\": 1,\n" +
    "  \"hashAlgorithmVersion\": \"fnv1a-64-v1\",\n" +
    "  \"contentHash\": \"cbf29ce484222325\",\n" +
    "  \"topics\": [\n" +
    "    {\n" +
    "      \"id\": \"alpha\",\n" +
    "      \"source\": \"required.topics.tsv\",\n" +
    "      \"required\": true\n" +
    "    }\n" +
    "  ]\n" +
    "}\n"
  let parsed = @audit.parse_topic_lock(valid).unwrap()
  assert_eq(parsed.topics().length(), 1)
  assert_eq(parsed.topics()[0].id(), "alpha")
  assert_true(parsed.topics()[0].required())
  // Bad JSON shapes fail closed.
  assert_true(@audit.parse_topic_lock("") is Err(_))
  assert_true(@audit.parse_topic_lock("{") is Err(_))
  assert_true(@audit.parse_topic_lock("not json") is Err(_))
  assert_true(@audit.parse_topic_lock("[]") is Err(_))
  assert_true(@audit.parse_topic_lock("null") is Err(_))
  // A UTF-8 BOM is rejected rather than silently accepted.
  assert_true(@audit.parse_topic_lock("\u{FEFF}" + valid) is Err(_))
  // Missing top-level fields, one case per field.
  assert_true(
    @audit.parse_topic_lock(
      "{\"hashAlgorithmVersion\":\"fnv1a-64-v1\",\"contentHash\":\"cbf29ce484222325\",\"topics\":[{\"id\":\"a\",\"source\":\"s.tsv\"}]}",
    )
    is Err(_),
  )
  assert_true(
    @audit.parse_topic_lock(
      "{\"lockfileVersion\":1,\"contentHash\":\"cbf29ce484222325\",\"topics\":[{\"id\":\"a\",\"source\":\"s.tsv\"}]}",
    )
    is Err(_),
  )
  assert_true(
    @audit.parse_topic_lock(
      "{\"lockfileVersion\":1,\"hashAlgorithmVersion\":\"fnv1a-64-v1\",\"topics\":[{\"id\":\"a\",\"source\":\"s.tsv\"}]}",
    )
    is Err(_),
  )
  assert_true(
    @audit.parse_topic_lock(
      "{\"lockfileVersion\":1,\"hashAlgorithmVersion\":\"fnv1a-64-v1\",\"contentHash\":\"cbf29ce484222325\"}",
    )
    is Err(_),
  )
  // Unsupported schema/hash versions, malformed hash and empty topics.
  assert_true(
    @audit.parse_topic_lock(
      "{\"lockfileVersion\":2,\"hashAlgorithmVersion\":\"fnv1a-64-v1\",\"contentHash\":\"cbf29ce484222325\",\"topics\":[{\"id\":\"a\",\"source\":\"s.tsv\"}]}",
    )
    is Err(_),
  )
  assert_true(
    @audit.parse_topic_lock(
      "{\"lockfileVersion\":1,\"hashAlgorithmVersion\":\"sha256-v1\",\"contentHash\":\"cbf29ce484222325\",\"topics\":[{\"id\":\"a\",\"source\":\"s.tsv\"}]}",
    )
    is Err(_),
  )
  assert_true(
    @audit.parse_topic_lock(
      "{\"lockfileVersion\":1,\"hashAlgorithmVersion\":\"fnv1a-64-v1\",\"contentHash\":\"XYZ\",\"topics\":[{\"id\":\"a\",\"source\":\"s.tsv\"}]}",
    )
    is Err(_),
  )
  assert_true(
    @audit.parse_topic_lock(
      "{\"lockfileVersion\":1,\"hashAlgorithmVersion\":\"fnv1a-64-v1\",\"contentHash\":\"cbf29ce484222325\",\"topics\":[]}",
    )
    is Err(_),
  )
  // Per-topic missing id and source, wrong required type, unsupported field.
  assert_true(
    @audit.parse_topic_lock(
      "{\"lockfileVersion\":1,\"hashAlgorithmVersion\":\"fnv1a-64-v1\",\"contentHash\":\"cbf29ce484222325\",\"topics\":[{\"source\":\"s.tsv\"}]}",
    )
    is Err(_),
  )
  assert_true(
    @audit.parse_topic_lock(
      "{\"lockfileVersion\":1,\"hashAlgorithmVersion\":\"fnv1a-64-v1\",\"contentHash\":\"cbf29ce484222325\",\"topics\":[{\"id\":\"a\"}]}",
    )
    is Err(_),
  )
  assert_true(
    @audit.parse_topic_lock(
      "{\"lockfileVersion\":1,\"hashAlgorithmVersion\":\"fnv1a-64-v1\",\"contentHash\":\"cbf29ce484222325\",\"topics\":[{\"id\":\"a\",\"source\":\"s.tsv\",\"required\":\"yes\"}]}",
    )
    is Err(_),
  )
  assert_true(
    @audit.parse_topic_lock(
      "{\"lockfileVersion\":1,\"hashAlgorithmVersion\":\"fnv1a-64-v1\",\"contentHash\":\"cbf29ce484222325\",\"topics\":[{\"id\":\"a\",\"source\":\"/etc/passwd\"}]}",
    )
    is Err(_),
  )
  assert_true(
    @audit.parse_topic_lock(
      "{\"lockfileVersion\":1,\"hashAlgorithmVersion\":\"fnv1a-64-v1\",\"contentHash\":\"cbf29ce484222325\",\"topics\":[{\"id\":\"a\",\"source\":\"dir\\\\s.tsv\"}]}",
    )
    is Err(_),
  )
  // Duplicate topic ids are rejected.
  assert_true(
    @audit.parse_topic_lock(
      "{\"lockfileVersion\":1,\"hashAlgorithmVersion\":\"fnv1a-64-v1\",\"contentHash\":\"cbf29ce484222325\",\"topics\":[{\"id\":\"a\",\"source\":\"s.tsv\"},{\"id\":\"a\",\"source\":\"s.tsv\"}]}",
    )
    is Err(_),
  )
  // Omitted required defaults to false.
  let optional = @audit.parse_topic_lock(
    "{\"lockfileVersion\":1,\"hashAlgorithmVersion\":\"fnv1a-64-v1\",\"contentHash\":\"cbf29ce484222325\",\"topics\":[{\"id\":\"a\",\"source\":\"s.tsv\"}]}",
  ).unwrap()
  assert_true(!optional.topics()[0].required())
}

///|
test "lock comparison separates missing, added and baseline-drift" {
  let source_topics = [lock_spec("alpha", "Alpha"), lock_spec("beta", "Beta")]
  let lock = @audit.build_topic_lock(
    "required.topics.tsv", "alpha\tAlpha\nbeta\tBeta\n", source_topics,
  ).unwrap()
  // Same source and target: clean.
  let clean = @audit.compare_topic_lock(
    lock, "required.topics.tsv", source_topics, source_topics,
  ).unwrap()
  assert_true(clean.is_clean())
  assert_eq(clean.exit_code(), 0)
  assert_eq(clean.missing().length(), 0)
  assert_eq(clean.added().length(), 0)
  assert_eq(clean.drift().length(), 0)
  // Added target topic: listed, not an error, exit 0.
  let with_extra = [
    lock_spec("alpha", "Alpha"),
    lock_spec("beta", "Beta"),
    lock_spec("gamma", "Gamma"),
  ]
  let added = @audit.compare_topic_lock(
    lock, "required.topics.tsv", source_topics, with_extra,
  ).unwrap()
  assert_true(added.is_clean())
  assert_eq(added.exit_code(), 0)
  assert_eq(added.added().length(), 1)
  assert_eq(added.added()[0], "gamma")
  assert_true(added.to_text().contains("added (1):"))
  assert_true(added.to_text().contains("- gamma"))
  assert_eq(
    added.to_json(),
    "{\"kind\":\"facet-lock-comparison\",\"source\":\"required.topics.tsv\",\"baselineTopics\":2,\"targetTopics\":3,\"clean\":true,\"exitCode\":0,\"missing\":[],\"added\":[\"gamma\"],\"baselineDrift\":[]}",
  )
  let _ = @json.parse(added.to_json())
  // Missing target topic: exit 1.
  let only_alpha = [lock_spec("alpha", "Alpha")]
  let missing = @audit.compare_topic_lock(
    lock, "required.topics.tsv", source_topics, only_alpha,
  ).unwrap()
  assert_true(!missing.is_clean())
  assert_eq(missing.exit_code(), 1)
  assert_eq(missing.missing().length(), 1)
  assert_eq(missing.missing()[0], "beta")
  assert_true(missing.to_text().contains("missing (1):"))
  assert_true(missing.to_text().contains("- beta"))
  // Source label changed for the same id: baseline drift, exit 3.
  let drift = @audit.compare_topic_lock(
    lock, "renamed.topics.tsv", source_topics, source_topics,
  ).unwrap()
  assert_eq(drift.exit_code(), 3)
  assert_eq(drift.drift().length(), 2)
  assert_eq(drift.drift()[0].id(), "alpha")
  assert_eq(drift.drift()[0].baseline_source(), "required.topics.tsv")
  assert_eq(drift.drift()[0].current_source(), "renamed.topics.tsv")
  assert_true(drift.drift()[0].baseline_required())
  assert_true(drift.drift()[0].current_required())
  assert_true(drift.to_text().contains("baseline-drift (2):"))
  assert_true(
    drift
    .to_text()
    .contains("source \"required.topics.tsv\" -> \"renamed.topics.tsv\""),
  )
  // Drift takes precedence over missing when both occur.
  let both = @audit.compare_topic_lock(
    lock, "renamed.topics.tsv", source_topics, only_alpha,
  ).unwrap()
  assert_eq(both.missing().length(), 1)
  assert_eq(both.drift().length(), 2)
  assert_eq(both.exit_code(), 3)
  // SARIF carries missing and drift rules deterministically.
  let sarif = both.to_sarif()
  let _ = @json.parse(sarif)
  assert_true(sarif.contains("\"version\":\"2.1.0\""))
  assert_true(sarif.contains("\"ruleId\":\"missing\""))
  assert_true(sarif.contains("\"ruleId\":\"baseline-drift\""))
  assert_eq(sarif.split("\"ruleId\":").collect().length(), 4)
}

///|
test "lock required-marker drift is reported for the same id" {
  let lock = @audit.parse_topic_lock(
    "{\n" +
    "  \"lockfileVersion\": 1,\n" +
    "  \"hashAlgorithmVersion\": \"fnv1a-64-v1\",\n" +
    "  \"contentHash\": \"cbf29ce484222325\",\n" +
    "  \"topics\": [\n" +
    "    { \"id\": \"alpha\", \"source\": \"required.topics.tsv\" },\n" +
    "    { \"id\": \"beta\", \"source\": \"required.topics.tsv\", \"required\": true }\n" +
    "  ]\n" +
    "}\n",
  ).unwrap()
  let source_topics = [lock_spec("alpha", "Alpha"), lock_spec("beta", "Beta")]
  let report = @audit.compare_topic_lock(
    lock, "required.topics.tsv", source_topics, source_topics,
  ).unwrap()
  assert_eq(report.exit_code(), 3)
  assert_eq(report.drift().length(), 1)
  assert_eq(report.drift()[0].id(), "alpha")
  assert_true(!report.drift()[0].baseline_required())
  assert_true(report.drift()[0].current_required())
  assert_true(report.to_text().contains("required false -> true"))
  assert_eq(report.missing().length(), 0)
  assert_eq(report.added().length(), 0)
}
