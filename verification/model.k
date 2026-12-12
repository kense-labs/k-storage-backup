import std;
import storage_backup from "..";
import storage_backup.internal.backup_zip;
fn law(index: i64, expected: bool, actual: bool, post: bool) {
    print(index, " ", if expected { 1 } else { 0 }, " ", if actual { 1 } else { 0 }, " ", if post { 1 } else { 0 });
}
import storage_backup.internal.backup_sha;
fn main() {
    var k = 0; var data = str(""); for i in 4096 { data.push(0); }
    let hash = backup_sha::sha256(data); data.append(hash);
    let lengths = [0, 4095, 4096, 4127, 4128]; for n in lengths { for bit in 8 { for mode in 4 {
        var image = str(data); var want_hash = hash; let mask = (1 << bit) as u8;
        if mode == 1 { image[bit * 511] ^= mask; } if mode == 2 { image[4096 + bit] ^= mask; } if mode == 3 { want_hash[bit] ^= mask; }
        var out = storage_backup::Receipt { pages: 42, .. }; let rc = storage_backup::inspect(image[..n], want_hash, out);
        let want = n == 4128 && mode == 0; law(k, want, rc == 0, out.pages == (if want { 1 } else { 42 })); k += 1;
    } } }
    let ages = [299, 300, 301]; for age in ages { for keep in 4 {
        let files = [storage_backup::File { "snap-7", 1 }, storage_backup::File { "snap-8.zip", 0 }, storage_backup::File { "snap.part", 500 - age }]; var ids: i64[>..] = [];
        let rc = storage_backup::retention(files, "snap", keep, 500, ids);
        let count = if keep == 0 { 0 } else { (if age == 301 { 1 } else { 0 }) + (if keep == 1 { 1 } else { 0 }) };
        law(k, count > 0, ids.len > 0, rc == 0 && ids.len == count && (count == 0 || ids[0] == (if age == 301 { 2 } else { 0 }))); k += 1;
    } }
    archive_cases(k, data, hash);
}
fn archive_cases(start: i64, source: const u8[:], digest: const u8[:]) {
    var index = start;
    for flags in 128 {
        var body = str(source); var expected = str(digest);
        if (flags & 1) != 0 { body[0] ^= 1; }
        if (flags & 2) != 0 { body[4096] ^= 1; }
        if (flags & 4) != 0 { expected[31] ^= 1; }
        if (flags & 8) != 0 { body.pop(); }
        let budget = if (flags & 16) == 0 { 4128 } else { 4127 };
        var zip = str(""); assert(backup_zip::pack_single("snapshot", body, 65536, zip));
        if (flags & 32) != 0 { zip.pop(); }
        if (flags & 64) != 0 { zip[38] ^= 1; }
        var out = str("old"); var receipt = storage_backup::Receipt { pages: 42, changed: true, .. };
        let rc = storage_backup::decode_archive(zip, expected, budget, out, receipt);
        let post = if flags == 0 { out[..] == source && receipt.hash[..] == digest && receipt.pages == 1 && !receipt.changed } else { out[..] == "old" && receipt.pages == 42 && receipt.changed };
        law(index, flags == 0, rc == 0, post); index += 1;
    }
    var reference = str(""); assert(backup_zip::pack_single("snap", source, 65536, reference));
    for position in 33 { for delta in [-1, 0, 1] { for bad in 2 {
        var expected = str(digest); if position < 32 { expected[position] ^= 1; }
        var zip = str("old"); var r = storage_backup::Receipt { pages: 99, .. };
        let rc = storage_backup::encode_archive(source, if bad == 0 { "snap" } else { "../x" }, expected, reference.len + delta, zip, r);
        let want = position == 32 && delta >= 0 && bad == 0;
        let post = if want { r.pages == 1 && r.hash[..] == digest && zip[..] == reference[..] } else { r.pages == 99 && zip[..] == "old" };
        law(index, want, rc == 0, post); index += 1;
    } } }
}
