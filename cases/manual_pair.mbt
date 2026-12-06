///|
/// Synthetic bilingual manuals with one deliberate historical-style gap:
/// the translated manual omitted the migration rollback topic.
pub fn migration_manual_pair() -> (String, String) {
  let source = "# Upgrade overview {#upgrade}\n" +
    "## Back up data {#backup}\n" +
    "## Roll back a failed migration {#rollback}\n" +
    "## Verify the new version {#verify}\n"
  let translated = "# 升级概述 {#upgrade}\n" +
    "## 数据备份 {#backup}\n" +
    "## 验证新版本 {#verify}\n"
  (source, translated)
}

///|
pub fn migration_gap_report() -> @audit.CoverageReport {
  let (source, translated) = migration_manual_pair()
  @audit.compare("upgrade-en.md", source, "upgrade-zh.md", translated)
}
