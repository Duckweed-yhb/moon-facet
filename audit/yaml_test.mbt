///|
/// YAML is an input adapter, not a second pipeline: these tests pin that a YAML
/// specification and its JSON equivalent produce the same capability ids, that
/// a YAML capability list reaches the same list adapter, and that constructs the
/// reader does not implement fail closed instead of degrading to an empty list.
test "YAML spec yields the same topic ids as the same spec in JSON" {
  let json_text =
    #|{
    #|  "openapi": "3.1.0",
    #|  "info": {"title": "Backup API", "version": "1.4.0"},
    #|  "paths": {
    #|    "/backups": {
    #|      "get": {"operationId": "listBackups", "summary": "List backup jobs"},
    #|      "post": {"summary": "Start a backup"}
    #|    },
    #|    "/backups/{backup_id}": {
    #|      "get": {"summary": "Read one backup job"},
    #|      "delete": {"summary": "Discard a backup job"}
    #|    }
    #|  }
    #|}
  let yaml_text =
    #|openapi: 3.1.0
    #|info:
    #|  title: Backup API
    #|  version: 1.4.0
    #|paths:
    #|  /backups:
    #|    get:
    #|      operationId: listBackups
    #|      summary: List backup jobs
    #|    post:
    #|      summary: Start a backup
    #|  /backups/{backup_id}:
    #|    get:
    #|      summary: Read one backup job
    #|    delete:
    #|      summary: Discard a backup job
  let from_json = @audit.parse_json_inventory(json_text).unwrap()
  let from_yaml = @audit.parse_yaml_inventory(yaml_text).unwrap()
  let forward = @audit.compare_inventory_checked(
    "spec.json", from_json, "spec.yaml", from_yaml,
  ).unwrap()
  assert_true(forward.is_clean())
  let backward = @audit.compare_inventory_checked(
    "spec.yaml", from_yaml, "spec.json", from_json,
  ).unwrap()
  assert_true(backward.is_clean())
}

///|
test "YAML spec dropping one operation is reported with its topic id" {
  let required =
    #|paths:
    #|  /backups:
    #|    get:
    #|      summary: List backup jobs
    #|    post:
    #|      summary: Start a backup
    #|  /backups/{backup_id}:
    #|    delete:
    #|      summary: Discard a backup job
  let delivered =
    #|paths:
    #|  /backups:
    #|    get:
    #|      summary: List backup jobs
    #|  /backups/{backup_id}:
    #|    delete:
    #|      summary: Discard a backup job
  let required_topics = @audit.parse_yaml_inventory(required).unwrap()
  let delivered_topics = @audit.parse_yaml_inventory(delivered).unwrap()
  let report = @audit.compare_inventory_checked(
    "required.yaml", required_topics, "delivered.yaml", delivered_topics,
  ).unwrap()
  assert_false(report.is_clean())
  let text = report.to_text()
  assert_true(text.contains("missing topic post-backups"))
}

///|
test "YAML capability list uses the same list adapter as JSON" {
  let yaml_text =
    #|capabilities:
    #|  - id: backup
    #|    title: Back up data
    #|  - id: rollback
    #|    title: Roll back a failed migration
  let from_yaml = @audit.parse_yaml_inventory(yaml_text).unwrap()
  let from_tsv = @audit.parse_inventory_manifest(
    "backup\tBack up data\nrollback\tRoll back a failed migration\n",
  ).unwrap()
  let report = @audit.compare_inventory_checked(
    "handbook.tsv", from_tsv, "capabilities.yaml", from_yaml,
  ).unwrap()
  assert_true(report.is_clean())
}

///|
test "YAML reader handles quotes, comments, flow and block scalars" {
  let text =
    #|# leading comment
    #|---
    #|name: "quoted: value"   # trailing comment
    #|single: 'it''s here'
    #|flow_list: [alpha, 2, true, null]
    #|flow_map: {id: auth, title: 账户安全}
    #|nested:
    #|  - id: backup
    #|    title: 数据备份
    #|  - id: rollback
    #|    title: 回滚
    #|literal: |
    #|  first line
    #|  second line
    #|folded: >
    #|  folded into
    #|  one line
    #|...
  let root = @audit.parse_yaml(text).unwrap()
  let rendered = root.stringify()
  assert_eq(
    rendered, "{\"name\":\"quoted: value\",\"single\":\"it's here\",\"flow_list\":[\"alpha\",2,true,null],\"flow_map\":{\"id\":\"auth\",\"title\":\"账户安全\"},\"nested\":[{\"id\":\"backup\",\"title\":\"数据备份\"},{\"id\":\"rollback\",\"title\":\"回滚\"}],\"literal\":\"first line\\nsecond line\\n\",\"folded\":\"folded into one line\\n\"}",
  )
}

///|
test "YAML constructs the reader does not implement fail closed" {
  let tab_indented = "paths:\n\t/backups:\n\t\tget:\n\t\t\tsummary: List\n"
  assert_true(@audit.parse_yaml_inventory(tab_indented) is Err(_))
  let anchored = "base: &anchor\n  paths: {}\ncopy: *anchor\n"
  assert_true(@audit.parse_yaml(anchored) is Err(_))
  let tagged = "value: !!str 42\n"
  assert_true(@audit.parse_yaml(tagged) is Err(_))
  let duplicated =
    #|paths:
    #|  /a:
    #|    get:
    #|      summary: A
    #|  /a:
    #|    post:
    #|      summary: B
  assert_true(@audit.parse_yaml_inventory(duplicated) is Err(_))
  let two_documents =
    #|paths:
    #|  /a:
    #|    get:
    #|      summary: A
    #|---
    #|paths:
    #|  /b:
    #|    get:
    #|      summary: B
  assert_true(@audit.parse_yaml_inventory(two_documents) is Err(_))
  // An empty capability list parses to an empty inventory (YAML invents no
  // topics) and is then refused where it matters: as the required side.
  let empty_list = "capabilities: []\n"
  let empty_topics = @audit.parse_yaml_inventory(empty_list).unwrap()
  let ordered = @audit.parse_inventory_manifest("backup\tBack up data\n").unwrap()
  assert_true(
    @audit.compare_inventory_checked(
      "capabilities.yaml", empty_topics, "handbook.tsv", ordered,
    )
    is Err(_),
  )
  // A spec-looking key with a non-object body fails closed too.
  let bad_container = "paths:\n  - /a\n"
  assert_true(@audit.parse_yaml_inventory(bad_container) is Err(_))
}
