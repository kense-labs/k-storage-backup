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

## 压缩快照

zip_snapshot(src, dst, name, expected, budget, out) 先验证原始快照的 4096 字节对齐、尾部摘要和独立传入的 SHA-256 摘要，再写出一个 DEFLATE 成员。name 是归档内的 UTF-8 基名，budget 限制整个 ZIP 输出。unzip_snapshot(src, dst, expected, budget, out) 检查单文件 ZIP32 结构、CRC 和解压后的双重摘要，budget 限制含摘要的原始快照。仅按调用者传入的 dst 发布，不根据成员名创建文件。

两个接口均要求受信目录、不可变源文件和单写入者。成功返回 0，目标相同时 changed 为 false，否则原子替换。拒绝时保留回执，5 表示 ZIP 或预算错误。encode_archive 和 decode_archive 提供同样校验的内存接口。压缩输入上限 76000000 字节，原始快照上限 67108896 字节。固定时间戳，单成员，不支持 ZIP64、加密和归档注释。不会验证数据库页和租约引用，恢复应再运行 k-storage-bplus 的检查。
