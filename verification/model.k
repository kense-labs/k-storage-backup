import std;
import storage_backup from "..";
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
}
