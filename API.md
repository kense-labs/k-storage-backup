# 一致性备份接口草案

建议导入名为 `storage_backup`。以下为讨论用伪签名，未承诺 K ABI。

```text
copy_snapshot(input, options) -> Result
backup_diagnostic(error) -> Diagnostic
```

| 契约 | 含义 |
| --- | --- |
| 输入 | 数据页与更新序列，首个夹具使用「为一致性备份构造最小有效数据页与更新序列，调用 copy_snapshot。对照组覆盖跨页记录和重启回放」 |
| 成功 | 返回记录及恢复状态，可按[验收用例](ACCEPTANCE.md)复核 |
| 失败 | 保留错误分类和出错上下文。损坏页不得当作有效记录 |
| 生命周期 | 调用方持有输入。跨调用保存的数据须显式复制或转移所有权 |
