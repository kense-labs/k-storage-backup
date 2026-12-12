# 有限域契约验证

- 实现提交 `665255b286b0ec468202a94a879e755be6c7f2ba`，工具 `k v0.4.1-65-gaa152f5 (runtime ad0b647c1a57)`
- [端到端程序](../tests/e2e.k) 通过。验证范围为复制不可变的 4096 字节分页快照，要求尾部 SHA-256 与独立传入的可信摘要同时匹配。最多 64 MiB 加摘要，单写者私有目录，目标相同则跳过，否则原子替换。按前缀、文件名时间或修改时间计算保留计划，零表示禁用，列出超过五分钟的临时文件，只返回索引不删除。支持单文件 ZIP32 压缩与解压。未验证数据库内部、保证掉电持久性或支持在线库。
- [独立判据及枚举](model.k) 生成 498 个观察值，期望为真的有 16 个，为假的有 482 个。
- 输入边界为五个长度、八个翻转位与四种完整性条件，另含三种临时文件年龄与四档保留数量。临时文件实测跨页复制、重复调用、随机截断重开和目标保留。未穷举文件系统竞态、摘要碰撞或任意命名。 保留 0d06625 的 172 项，增加 128 种解压数据、摘要与预算的故障组合及 198 项压缩边界。检查原始摘要并在失败时保留回执及输出。
- 契约文件 SHA-256 为 `e7f774e8db40cab4ff47c0bd06c7246033e8aee170901b2728b0aa32581dff02`。

## 结果

```text
states: 995 generated, 498 distinct, 0 left on queue, depth 2
actions (times enabled): Done=497 Evaluate=497
VERDICT: PASS
states: 997 generated, 499 distinct, 0 left on queue, depth 2
actions (times enabled): Done=498 Evaluate=498
VERDICT: PASS
```

TLC 穷举前 N−1 和全部 N 个观察值。每个编号由 K 测试程序的循环确定。每行包含编号、独立预期、实际判定与后置条件。模型校验判定相符且后置条件成立。检查对象是实际 K 代码在有限域内的结果表，不覆盖未枚举输入、真实并发交错、编译器正确性或外部服务行为。

## 反例

在临时副本把 `inspect(bytes, expected, tmp)` 改为 `inspect(bytes, bytes[bytes.len - 32..], tmp)` 后，第 176 号观察值出现反例。预期 0，实际 1，后置条件 0。模型中反转 Observed 判断也触发 ContractHolds 违规。原始源码未被更改。

## 复核

运行 `k run tests/e2e.k` 和 `k run verification/model.k`。正式复核使用 kense 主仓库的 [验证脚本](https://github.com/kense-labs/kense/blob/main/ecosystem/verify.py) 和 dmoka/skills 的 model-check-design 工具。
