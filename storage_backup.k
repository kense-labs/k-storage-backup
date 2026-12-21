namespace storage_backup;
import std;
import os;
import .internal.backup_sha;
import .internal.backup_zip;
struct Receipt { pages: i64 = 0, hash: u8[32] = [0; 32], changed: bool = false, }
inline fn backup_diagnostic(rc: i64) -> const u8[:] {
    if rc == 5 { return "invalid archive or output limit"; } if rc == 0 { return "ok"; } if rc == 1 { return "invalid path or digest"; } if rc == 2 { return "incomplete snapshot"; } if rc == 3 { return "digest mismatch"; } return "filesystem error";
}
inline fn inspect(data: const u8[:], expected: const u8[:], out: Receipt&) -> i64 {
    if expected.len != 32 { return 1; }
    if data.len < 4128 || data.len > 67108896 || (data.len & 4095) != 32 { return 2; }
    let n = data.len - 32; let hash = backup_sha::sha256(data[..n]);
    if hash[..] != data[n..] || hash[..] != expected { return 3; }
    out = Receipt { n >> 12, hash, false }; return 0;
}
inline fn read_bounded(file: const u8[:], out: u8[>..]&) -> bool {
    let fd = os_reader::open(file); if fd == 0 { return false; } defer os_reader::close(fd);
    loop { let n = os_reader::read(fd, out, 65536); if n < 0 || out.len > 67108896 { return false; } if n == 0 { return true; } }
}
// The expected digest comes from the caller's trusted snapshot inventory.
fn copy_snapshot(src: const u8[:], dst: const u8[:], expected: const u8[:], out: Receipt&) -> i64 {
    if src.len == 0 || dst.len == 0 || src == dst || contains(src, 0) || contains(dst, 0) || expected.len != 32 { return 1; }
    var data: u8[>..] = []; if stat_kind(src, false) != 1 || !read_bounded(src, data) { return 4; }
    var tmp = Receipt { .. }; let rc = inspect(data, expected, tmp); if rc != 0 { return rc; }
    let kind = stat_kind(dst, false);
    if kind == 1 { var prior: u8[>..] = []; if !read_bounded(dst, prior) { return 4; }
        if prior == data { out = tmp; return 0; } }
    else if kind != 0 { return 4; }
    if !write_file_atomic(dst, data) { return 4; }
    tmp.changed = true; out = tmp; return 0;
}
struct File { name: u8[..255] = "", modified: i64 = 0, }
inline fn timestamp(f: const File&) -> i64 {
    var n = f.name.len; if ends_with(f.name, ".zip") { n -= 4; }
    var i = n; while i > 0 && f.name[i - 1] != 45 { i -= 1; }
    if i == n { return f.modified; } for c in f.name[i..n] { if c < 48 || c > 57 { return f.modified; } }
    let value, ok = parse_int(f.name[i..n]); return if ok { value } else { f.modified };
}
// Produce indices only. Never remove files. Equal timestamps retain input order.
fn retention(files: const File[:], prefix: const u8[:], keep: i64, now: i64, remove: i64[>..]&) -> i64 {
    if prefix.len == 0 || files.len > 1024 || now < 0 || keep < 0 { return 1; }
    var ordered: i64[>..] = []; var ordered_ts: i64[>..] = []; var stale: i64[>..] = [];
    if keep == 0 { remove.clear(); return 0; }
    for i in files.len {
        let f = files[i]; if f.name.len == 0 || f.name[..] == "." || f.name[..] == ".." || contains(f.name, 0) || contains(f.name, 47) || f.modified < 0 { return 1; }
        for j in i { if files[j].name.len == f.name.len && files[j].name[..] == f.name[..] { return 1; } }
        if ends_with(f.name, ".part") { if now - f.modified > 300 { stale.push(i); } continue; }
        if !starts_with(f.name, prefix) { continue; }
        let ts = timestamp(f); var pos = ordered.len; ordered.push(i); ordered_ts.push(ts);
        while pos > 0 && ordered_ts[pos - 1] < ts { ordered[pos] = ordered[pos - 1]; ordered_ts[pos] = ordered_ts[pos - 1]; pos -= 1; }
        ordered[pos] = i; ordered_ts[pos] = ts;
    }
    remove.clear(); for j in stale { remove.push(j); } for i in ordered.len { if i >= keep { remove.push(ordered[i]); } } return 0;
}

// expected is always the trusted digest of the uncompressed database pages.
inline fn encode_archive(data: const u8[:], name: const u8[:], expected: const u8[:], budget: i64, zip: u8[>..]&, out: Receipt&) -> i64 {
    var tmp = Receipt { .. }; let rc = inspect(data, expected, tmp); if rc != 0 { return rc; }
    if !backup_zip::pack_single(name, data, budget, zip) { return 5; }
    out = tmp; return 0;
}
inline fn decode_archive(zip: const u8[:], expected: const u8[:], budget: i64, data: u8[>..]&, out: Receipt&) -> i64 {
    if expected.len != 32 { return 1; }
    var bytes: u8[>..] = []; var info = backup_zip::Member { .. };
    if !backup_zip::unpack_single(zip, budget, bytes, info) { return 5; }
    var tmp = Receipt { .. }; let rc = inspect(bytes, expected, tmp); if rc != 0 { return rc; }
    data.clear(); data.append(bytes); out = tmp; return 0;
}
inline fn read_archive(path: const u8[:], data: u8[>..]&) -> bool {
    let fd = os_reader::open(path); if fd == 0 { return false; } defer os_reader::close(fd);
    loop { let n = os_reader::read(fd, data, 65536); if n < 0 || data.len > 76000000 { return false; } if n == 0 { return true; } }
}
fn transfer_archive(src: const u8[:], dst: const u8[:], name: const u8[:], expected: const u8[:], budget: i64, pack: bool, out: Receipt&) -> i64 {
    if src.len == 0 || dst.len == 0 || src == dst || contains(src, 0) || contains(dst, 0) || expected.len != 32 || budget < 0 { return 1; }
    if stat_kind(src, false) != 1 { return 4; }
    var bytes: u8[>..] = []; var result: u8[>..] = []; var tmp = Receipt { .. };
    if pack {
        if !read_bounded(src, bytes) { return 4; }
        let rc = encode_archive(bytes, name, expected, budget, result, tmp); if rc != 0 { return rc; }
    } else {
        if !read_archive(src, bytes) { return 4; }
        let rc = decode_archive(bytes, expected, budget, result, tmp); if rc != 0 { return rc; }
    }
    let kind = stat_kind(dst, false);
    if kind == 1 {
        var prior: u8[>..] = []; if !read_archive(dst, prior) { return 4; }
        if prior[..] == result[..] { out = tmp; return 0; }
    } else if kind != 0 { return 4; }
    if !write_file_atomic(dst, result) { return 4; }
    tmp.changed = true; out = tmp; return 0;
}
inline fn zip_snapshot(src: const u8[:], dst: const u8[:], name: const u8[:], expected: const u8[:], budget: i64, out: Receipt&) -> i64 {
    return transfer_archive(src, dst, name, expected, budget, true, out);
}
inline fn unzip_snapshot(src: const u8[:], dst: const u8[:], expected: const u8[:], budget: i64, out: Receipt&) -> i64 {
    return transfer_archive(src, dst, "", expected, budget, false, out);
}
