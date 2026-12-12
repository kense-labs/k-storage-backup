# k-storage-backup

K0680 · 一致性备份 · **实验性实现** · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

复制不可变的 4096 字节分页快照，要求尾部 SHA-256 与独立传入的可信摘要同时匹配。最多 64 MiB 加摘要，单写者私有目录，目标相同则跳过，否则原子替换。按前缀、文件名时间或修改时间计算保留计划，零表示禁用，列出超过五分钟的临时文件，只返回索引不删除。支持单文件 ZIP32 压缩与解压。未验证数据库内部、保证掉电持久性或支持在线库。

## 使用与验证

在消费项目运行 `k add kense-labs/k-storage-backup` 和 `k lock`，然后在源码中使用 `import storage_backup;`。

[实现](storage_backup.k) · [端到端示例](tests/e2e.k) · [验证记录与反例](verification/README.md)

~~~sh
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
~~~

五个长度、八个翻转位与四种完整性条件，另含三种临时文件年龄与四档保留数量。临时文件实测跨页复制、重复调用、随机截断重开和目标保留。未穷举文件系统竞态、摘要碰撞或任意命名。 保留 0d06625 的 172 项，增加 128 种解压数据、摘要与预算的故障组合及 198 项压缩边界。检查原始摘要并在失败时保留回执及输出。

[设计](DESIGN.md)、[接口草案](API.md)和[验收规划](ACCEPTANCE.md)保留立项时的约定。已验证边界以当前证据为准。
