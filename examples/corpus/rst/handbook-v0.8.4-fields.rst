Atlas Vault 管理员手册（0.8.4，字段列表回放）
============================================

本文件回放 reStructuredText 字段列表（`:name: body`）：字段名可含空格、空字段体允许、
字段体可续行缩进，空行后的缩进段落仍属于同一字段体。

账户安全 {#account-security}
==============================

:Owner: Platform Security
:Review Cycle: quarterly
:Notes:
   新建账户默认只读，需要管理员显式追加写权限。
   角色变更写入审计日志。

审计日志 {#audit-log}
======================

:Retention: 90 days

   日志按天分区，导出任务异步执行。

:Export Format: JSONL

备份计划 {#backup-schedule}
==============================

:Target: cluster
:Window: 02:00-04:00

恢复点 {#restore-point}
==============================

:Checksum: sha256
:Retention:
   Keep two generations.

手动恢复 {#manual-restore}
==============================

:Scope: whole cluster or namespace

集群升级 {#cluster-upgrade}
==============================

:Order: control plane
   node pools
   add-ons

审计导出 {#audit-export}
==============================

:Format: controlled file
:Empty Field:
   Export tasks record initiator and completion time.
