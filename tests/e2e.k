import std;
import storage_backup from "..";
import os;
import storage_backup.internal.backup_sha;
fn main() {
    var dir = str(""); assert(temp_dir(dir)); let src = str(dir, "/snap-", random_seed()); let dst = str(src, ".copy");
    var data = str(""); for i in 8192 { data.push((i % 251) as u8); }
    let hash = backup_sha::sha256(data); data.append(hash); assert(write_file_atomic(src, data)); defer delete_file(src);
    archive_checks(src, data, hash);
    var r = storage_backup::Receipt { .. }; assert(storage_backup::copy_snapshot(src, dst, hash, r) == 0 && r.pages == 2 && r.changed); defer delete_file(dst);
    assert(storage_backup::copy_snapshot(src, dst, hash, r) == 0 && !r.changed);
    for i in 12 { let n = (random_seed() % (data.len as u64)) as i64; assert(write_file_atomic(src, data[..n]) && storage_backup::copy_snapshot(src, dst, hash, r) != 0 && !r.changed); var replay = str(""); assert(read_file(dst, replay) && replay == data); }
    data[4097] ^= 1; assert(write_file_atomic(src, data) && storage_backup::copy_snapshot(src, dst, hash, r) == 3); data[4097] ^= 1;
    var replay = str(""); assert(read_file(dst, replay) && replay == data && storage_backup::inspect(replay, hash, r) == 0);
    let files = [storage_backup::File { "snap-a-2.zip", 1 }, storage_backup::File { "snap-a-3", 1 }, storage_backup::File { "x.part", 699 }, storage_backup::File { "snap-a-4.part", 700 }, storage_backup::File { "other", 1 }, storage_backup::File { "snap-manual", 5 }];
    var ids: i64[>..] = []; assert(storage_backup::retention(files, "snap-", 2, 1000, ids) == 0 && ids.len == 2 && ids[0] == 2 && ids[1] == 0);
    assert(storage_backup::retention(files, "snap-", 0, 1000, ids) == 0 && ids.len == 0 && storage_backup::backup_diagnostic(3) == "digest mismatch"); print("E2E OK");
}
fn archive_checks(src: const u8[:], data: const u8[:], hash: const u8[:]) {
    let name = "etcd-snapshot-server-123";
    let zip = str(src, ".zip"); let path = str(src, ".restored");
    var out = storage_backup::Receipt { .. };
    assert(storage_backup::zip_snapshot(src, zip, name, hash, 76000000, out) == 0 && out.changed && out.pages == 2);
    defer delete_file(zip);
    assert(storage_backup::zip_snapshot(src, zip, name, hash, 76000000, out) == 0 && !out.changed);
    assert(write_file_atomic(path, "previous")); defer delete_file(path);
    assert(storage_backup::unzip_snapshot(zip, path, hash, data.len - 1, out) == 5 && !out.changed);
    var wrong = str(hash); wrong[0] ^= 1;
    assert(storage_backup::unzip_snapshot(zip, path, wrong, data.len, out) == 3 && !out.changed);
    var before = str(""); assert(read_file(path, before) && before[..] == "previous");
    assert(storage_backup::unzip_snapshot(zip, path, hash, data.len, out) == 0 && out.changed);
    assert(storage_backup::unzip_snapshot(zip, path, hash, data.len, out) == 0 && !out.changed);
    var bytes = str(""); assert(read_file(path, bytes) && bytes[..] == data);
    assert(write_file_atomic(zip, "broken") && storage_backup::unzip_snapshot(zip, path, hash, data.len, out) == 5 && !out.changed);
    var after = str(""); assert(read_file(path, after) && after[..] == data);
}
