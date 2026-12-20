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
    assert(storage_backup::retention(files, "snap-", 0, 1000, ids) == 0 && ids.len == 0 && storage_backup::backup_diagnostic(3) == "digest mismatch");
    // Exercise SHA-256 tail padding, dst-is-directory guard, UTF-8 ZIP + extra field + stored/dynamic/truncated deflate.
    var m60 = str(""); for i in 60 { m60.push(97); }
    let h60 = backup_sha::sha256(m60); assert(h60.len == 32);
    assert(write_file_atomic(src, data));
    assert(storage_backup::copy_snapshot(src, dir, hash, r) == 4);
    let zip2 = str(src, ".zip2");
    assert(storage_backup::zip_snapshot(src, zip2, "snap-1", hash, 76000000, r) == 0); defer delete_file(zip2);
    assert(storage_backup::unzip_snapshot(zip2, dir, hash, data.len, r) == 4);
    let bk_mix = "\x50\x4b\x03\x04\x14\x00\x00\x00\x08\x00\x00\x00\x00\x00\x13\x4f\xa3\x33\x96\x00\x00\x00\x9a\x04\x00\x00\x0b\x00\x04\x00\x73\x2d\xc3\xa9\xe4\xb8\xad\xf0\x9f\x98\x80\x55\x54\x00\x00\x00\x02\x00\xfd\xff\x48\x49\x85\x92\x41\x0e\x80\x20\x0c\x04\xfb\x35\x04\xc4\x27\x01\xea\xff\x00\x3f\xe5\xc9\x44\x86\xc3\xa6\x21\x5c\xf6\xd0\xee\x8c\xb9\xcd\x87\xb8\xa7\xe3\xfb\xf3\x39\x4f\xeb\xe3\xf9\x3f\x43\xde\x95\x6b\x1e\xe4\x9b\x21\xbf\xd5\x7b\x1e\xe4\xbb\x21\xef\xb1\x51\x46\x7e\x18\xf2\x01\x1b\x95\xe5\x06\xe4\x23\x36\xaa\xcb\x0d\xc8\xef\x6c\x69\xb9\x01\xf9\xc4\x96\x96\x1b\xc8\x81\x2d\x49\x0e\x6c\x49\x72\x60\x4b\x92\x03\x5b\x92\x1c\xa4\x4b\xe4\x20\x5d\x22\x07\xe9\x12\x39\x48\x97\xc8\x41\xba\x44\x0e\xd2\x25\x72\x90\x2e\x91\x83\x74\x89\x1c\xa4\x4b\xe4\x20\x5d\x22\x07\xe9\x12\x39\x28\x97\x5e\x50\x4b\x01\x02\x14\x00\x14\x00\x00\x00\x08\x00\x00\x00\x00\x00\x13\x4f\xa3\x33\x96\x00\x00\x00\x9a\x04\x00\x00\x0b\x00\x04\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x73\x2d\xc3\xa9\xe4\xb8\xad\xf0\x9f\x98\x80\x55\x54\x00\x00\x50\x4b\x05\x06\x00\x00\x00\x00\x01\x00\x01\x00\x3d\x00\x00\x00\xc3\x00\x00\x00\x00\x00";
    var dec_d = str("");
    assert(storage_backup::decode_archive(bk_mix, hash, 2048, dec_d, r) == 2);
    var bk_bad = str(bk_mix); bk_bad[14] ^= 1;
    assert(storage_backup::decode_archive(bk_bad, hash, 2048, dec_d, r) == 5);
    let bk_trunc = "\x50\x4b\x03\x04\x14\x00\x00\x00\x08\x00\x00\x00\x00\x00\x43\xbe\xb7\xe8\x01\x00\x00\x00\x01\x00\x00\x00\x05\x00\x00\x00\x74\x2e\x62\x69\x6e\x03\x50\x4b\x01\x02\x14\x00\x14\x00\x00\x00\x08\x00\x00\x00\x00\x00\x43\xbe\xb7\xe8\x01\x00\x00\x00\x01\x00\x00\x00\x05\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x74\x2e\x62\x69\x6e\x50\x4b\x05\x06\x00\x00\x00\x00\x01\x00\x01\x00\x33\x00\x00\x00\x24\x00\x00\x00\x00\x00";
    assert(storage_backup::decode_archive(bk_trunc, hash, 64, dec_d, r) == 5);
    print("E2E OK");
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
