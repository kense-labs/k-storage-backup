# k-storage-backup

K0680 · 一致性备份 · **v0.2.0** · K `>=0.8.5` · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

复制不可变的 4096 字节分页快照，要求尾部 SHA-256 与独立传入的可信摘要同时匹配。最多 64 MiB 加摘要，单写者私有目录，目标相同则跳过，否则原子替换。按前缀、文件名时间或修改时间计算保留计划，零表示禁用，列出超过五分钟的临时文件，只返回索引不删除。支持单文件 ZIP32 压缩与解压。未验证数据库内部、保证掉电持久性或支持在线库。

## 架构与安装

根门面 [`storage_backup.k`](storage_backup.k) 暴露公开类型与 API，核心实现隔离在 [`internal/`](internal/) 目录。

在消费项目运行以下命令安装并锁定兼容版本，随后在源码中 `import storage_backup;`：

```sh
k add kense-labs/k-storage-backup --version "^0.2.0"
k lock
k audit
```

## 本地验证与版本演进

[实现](storage_backup.k) · [端到端测试](tests/e2e.k) · [形式化验证与反例](verification/README.md) · [变更日志](CHANGELOG.md)

```sh
k task ci
# 或分步执行：
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
k publish --dry-run
```

验证域：五个长度、八个翻转位与四种完整性条件，另含三种临时文件年龄与四档保留数量。临时文件实测跨页复制、重复调用、随机截断重开和目标保留。未穷举文件系统竞态、摘要碰撞或任意命名。 保留 0d06625 的 172 项，增加 128 种解压数据、摘要与预算的故障组合及 198 项压缩边界。检查原始摘要并在失败时保留回执及输出。

[设计](DESIGN.md)、[接口草案](API.md)与[验收规划](ACCEPTANCE.md)保留立项约定；版本演进遵循 [SemVer 2.0.0](https://github.com/kense-labs/kense/blob/main/ecosystem/VERSIONING.md)。
