Atlas Vault 管理员手册（0.8.5，版本指令回放）
==========================================

本文件回放 reStructuredText 版本指令（`.. versionadded::`、`.. versionchanged::`、`.. deprecated::`）：
指令作用于紧随其后的标题能力，版本信息进入能力的 since / changed / deprecated 可选字段。

.. versionadded:: 1.0
   Initial capability set.

   The account surface starts with read-only defaults.

账户安全 {#account-security}
==============================

账户、角色与授权范围分开管理。

.. versionadded:: 1.1
.. versionchanged:: 1.4 Audit retention policy
   Retention is counted in days.

审计日志 {#audit-log}
======================

所有写操作、授权变更与登录事件都进入审计日志。

.. versionchanged:: 2.0 Reorganized schedule

备份计划 {#backup-schedule}
==============================

备份计划由目标集群、保留代数与执行窗口组成。

.. versionadded:: 1.2
.. versionchanged:: 1.8
.. deprecated:: 3.0 Use snapshots

恢复点 {#restore-point}
==============================

每次成功备份生成一个恢复点，记录时间、逻辑大小与校验和。

.. versionadded:: 1.3

手动恢复 {#manual-restore}
==============================

手动恢复把指定恢复点写回目标集群。

.. versionadded:: 2.0

集群升级 {#cluster-upgrade}
==============================

升级按控制平面、节点池、附加组件顺序推进。

.. versionadded:: 1.5
   Export tasks record initiator and completion time.

   Exported files are signed and expire after thirty days.

审计导出 {#audit-export}
==============================

审计日志可以按时间窗口导出为受控文件。
