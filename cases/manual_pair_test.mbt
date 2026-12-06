///|
test "migration fixture preserves the known rollback omission" {
  let report = @cases.migration_gap_report()
  assert_eq(report.required(), 4)
  assert_eq(report.covered(), 3)
  assert_eq(report.issues().length(), 1)
  assert_eq(report.issues()[0].topic_id(), "rollback")
  assert_true(report.to_text().contains("upgrade-en.md -> upgrade-zh.md: 3/4"))
}
