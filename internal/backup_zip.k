namespace backup_zip;

import std;
import .backup_deflate;

fn safe(name: const u8[:]) -> bool {
    if name.len == 0 || name[0] == '/' || contains(name, 92) || contains(name, 0) || contains(name, 58) { return false; }
    for part in split(name, '/') { if part == ".." || part == "." || part.len == 0 { return false; } }
    return !ends_with(name, "/");
}

fn update(previous: u32, s: const u8[:]) -> u32 {
    var state: u32 = previous ^ 0xffffffff;
    for c in s { state ^= c; for j in 8 { if (state & 1) != 0 { state = (state >> 1) ^ 0xedb88320; } else { state >>= 1; } } }
    return state ^ 0xffffffff;
}
fn checksum(s: const u8[:]) -> u32 { return update(0, s); }
fn verify(s: const u8[:], value: u32) -> bool { return checksum(s) == value; }

fn little(b: const u8[:], at: i64, n: i64) -> i64 {
    var x = 0; for j in n { x = x * 256 + b[at + n - j - 1]; } return x;
}
fn zip_diagnostic(name: const u8[:]) -> u8[>..] { return str("unsupported or invalid ZIP member ", name); }
fn open_member(data: const u8[:], name: const u8[:], budget: i64, out: u8[>..]&) -> bool {
    if !safe(name) { return false; }
    if data.len >= 30 && (little(data, 8, 2) == 8 || (data[6] & 8) != 0) {
        var m = Member { .. }; var body = str("");
        if !unpack_single(data, budget, body, m) || m.name != name { return false; }
        out.append(body); return true;
    }
    var p = 0;
    while p <= data.len - 30 {
        if little(data, p, 4) != 0x04034b50 { return false; }
        let flags = little(data, p + 6, 2); if flags != 0 && flags != 2048 { return false; }
        let length = little(data, p + 18, 4); let n = little(data, p + 26, 2);
        let start = p + 30 + n + little(data, p + 28, 2); let end = start + length;
        if end > data.len { return false; }
        if data[p + 30..p + 30 + n] == name {
            if length > budget || little(data, p + 8, 2) != 0 || little(data, p + 22, 4) != length { return false; }
            let bytes = data[start..end];
            if checksum(bytes) != little(data, p + 14, 4) { return false; }
            out.append(bytes); return true; }
        p = end;
    }
    return false;
}

// A complete single-file ZIP32 archive. Never use a member name as an output path.
struct Member { name: u8[..255] = "", method: i64 = 0, payload: i64 = 0, packed: i64 = 0, size: i64 = 0, crc: u32 = 0, descriptor: bool = false }
fn valid_extra(raw: const u8[:]) -> bool {
    var p = 0;
    while p < raw.len {
        if raw.len - p < 4 || little(raw, p, 2) == 1 { return false; }
        p += 4 + little(raw, p + 2, 2);
    }
    return p == raw.len;
}
fn valid_name(name: const u8[:]) -> bool {
    if name.len > 255 || !safe(name) || contains(name, 47) { return false; }
    var i = 0;
    while i < name.len {
        let b = name[i]; i += 1;
        if b < 32 || b == 127 { return false; }
        if b < 128 { continue; }
        if b < 194 || b > 244 { return false; }
        let extra = if b < 224 { 1 } else if b < 240 { 2 } else { 3 };
        if name.len - i < extra { return false; }
        let second = name[i];
        if (b == 224 && second < 160) || (b == 237 && second >= 160) || (b == 240 && second < 144) || (b == 244 && second >= 144) { return false; }
        for j in extra { if (name[i + j] & 192) != 128 { return false; } }
        i += extra;
    }
    return true;
}
fn inspect_single(data: const u8[:], budget: i64, out: Member&) -> bool {
    if budget < 0 || data.len < 100 || data.len > 76000000 { return false; }
    let end = data.len - 22;
    if little(data, end, 4) != 0x06054b50 || little(data, end + 4, 4) != 0 || little(data, end + 8, 4) != 0x00010001 || little(data, end + 20, 2) != 0 { return false; }
    let dir = little(data, end + 16, 4);
    if dir < 30 || dir + 46 > end || little(data, end + 12, 4) != end - dir || little(data, dir, 4) != 0x02014b50 { return false; }
    let flags = little(data, dir + 8, 2); let method = little(data, dir + 10, 2);
    let desc = (flags & 8) != 0;
    if (method != 0 && method != 8) || (flags & 0xf7f1) != 0 || (method == 0 && (flags & 6) != 0) { return false; }
    let name_len = little(data, dir + 28, 2); let extra = little(data, dir + 30, 2);
    let at = dir + 46 + name_len;
    if at + extra + little(data, dir + 32, 2) != end || little(data, dir + 34, 2) != 0 || little(data, dir + 42, 4) != 0 { return false; }
    let name = data[dir + 46..at];
    if !valid_name(name) || !valid_extra(data[at..at + extra]) { return false; }
    let mode = little(data, dir + 40, 2) & 0xf000;
    if (data[dir + 38] & 16) != 0 || (data[dir + 5] == 3 && mode != 0 && mode != 0x8000) { return false; }
    if little(data, 0, 4) != 0x04034b50 || data[4..14] != data[dir + 6..dir + 16] || little(data, 26, 2) != name_len { return false; }
    let payload = 30 + name_len + little(data, 28, 2);
    if payload > dir || data[30..30 + name_len] != name || !valid_extra(data[30 + name_len..payload]) { return false; }
    let crc = little(data, dir + 16, 4); let packed = little(data, dir + 20, 4); let size = little(data, dir + 24, 4);
    if size > budget || size > 67108896 || packed > dir - payload || (method == 0 && packed != size) { return false; }
    let stop = payload + packed;
    if desc {
        if dir - stop != 12 && dir - stop != 16 { return false; }
        if dir - stop == 16 && little(data, stop, 4) != 0x08074b50 { return false; }
        if data[dir - 12..dir] != data[dir + 16..dir + 28] { return false; }
        for p in [14, 18, 22] { let x = little(data, p, 4); if x != 0 && x != little(data, dir + p + 2, 4) { return false; } }
    } else if stop != dir || data[14..26] != data[dir + 16..dir + 28] { return false; }
    out = Member { name, method, payload, packed, size, crc as u32, desc }; return true;
}
fn unpack_single(data: const u8[:], budget: i64, out: u8[>..]&, info: Member&) -> bool {
    var m = Member { .. }; if !inspect_single(data, budget, m) { return false; }
    let body = data[m.payload..m.payload + m.packed];
    var bytes = str("");
    if m.method == 0 { bytes.append(body); }
    else if backup_deflate::decode_stream(body, m.size, bytes) != 0 { return false; }
    if bytes.len != m.size || checksum(bytes) != m.crc { return false; }
    out.clear(); out.append(bytes); info = m; return true;
}

struct Writer { bits: i64 = 0, n: i64 = 0 }
fn emit(dst: u8[>..]&, w: Writer&, value: i64, width: i64) {
    w.bits |= value << w.n; w.n += width;
    while w.n >= 8 { dst.push(w.bits as! u8); w.bits >>= 8; w.n -= 8; }
}
fn reverse(code: i64, width: i64) -> i64 {
    var r = 0; for i in width { r = (r << 1) | ((code >> i) & 1); } return r;
}
fn symbol(dst: u8[>..]&, w: Writer&, v: i64) {
    if v < 144 { emit(dst, w, reverse(v + 48, 8), 8); }
    else if v < 256 { emit(dst, w, reverse(v + 256, 9), 9); }
    else if v < 280 { emit(dst, w, reverse(v - 256, 7), 7); }
    else { emit(dst, w, reverse(v - 88, 8), 8); }
}
fn backref(dst: u8[>..]&, w: Writer&, length: i64, distance: i64) {
    let base = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258];
    var i = 0; while i < 28 && base[i + 1] <= length { i += 1; }
    symbol(dst, w, 257 + i);
    if i >= 8 && i < 28 { emit(dst, w, length - base[i], i / 4 - 1); }
    var d = distance - 1; var extra = 0;
    while d >= 4 { d >>= 1; extra += 1; }
    emit(dst, w, reverse(d + extra * 2, 5), 5);
    emit(dst, w, (distance - 1) & ((1 << extra) - 1), extra);
}
// One fixed-Huffman block, greedy 32 KiB LZ77 window, one candidate per hash.
fn compress(data: const u8[:], dst: u8[>..]&, limit: i64) -> bool {
    var w = Writer { .. }; emit(dst, w, 3, 3);
    var seen: u32[32768] = [0; 32768]; var p = 0;
    while p < data.len {
        if dst.len > limit { return false; }
        var length = 0; var distance = 0;
        if p + 2 < data.len {
            let slot = (((data[p] as i64) * 251 + data[p + 1]) * 251 + data[p + 2]) & 32767;
            let old = (seen[slot] as i64) - 1;
            seen[slot] = (p + 1) as u32;
            if old >= 0 && p - old <= 32768 {
                distance = p - old;
                let stop = min(258, data.len - p);
                while length < stop && data[old + length] == data[p + length] { length += 1; }
            }
        }
        if length >= 3 { backref(dst, w, length, distance); p += length; }
        else { symbol(dst, w, data[p]); p += 1; }
    }
    symbol(dst, w, 256); if w.n > 0 { emit(dst, w, 0, 8 - w.n); } return dst.len <= limit;
}
fn le(dst: u8[>..]&, value: i64, n: i64) { for i in n { dst.push((value >> (8 * i)) as! u8); } }
fn pack_single(name: const u8[:], data: const u8[:], budget: i64, out: u8[>..]&) -> bool {
    if !valid_name(name) || data.len > 67108896 || budget < 114 + 2 * name.len { return false; }
    var zip = str("PK\x03\x04\x14\0\x08\0\x08\0\0\0\x21\0");
    le(zip, 0, 8); le(zip, 0, 4); le(zip, name.len, 2); le(zip, 0, 2); zip.append(name);
    for c in name { if c >= 128 { zip[7] = 8; break; } }
    let start = zip.len; if !compress(data, zip, budget - 84 - name.len) { return false; }
    let size = zip.len - start;
    if size + 114 + 2 * name.len > budget { return false; }
    let crc = checksum(data);
    zip.append("PK\x07\x08"); le(zip, crc, 4); le(zip, size, 4); le(zip, data.len, 4);
    let dir = zip.len;
    zip.append("PK\x01\x02\x14\x03\x14\0\x08\0\x08\0\0\0\x21\0");
    zip[dir + 9] = zip[7];
    le(zip, crc, 4); le(zip, size, 4); le(zip, data.len, 4); le(zip, name.len, 2);
    le(zip, 0, 8); le(zip, 0x81800000, 4); le(zip, 0, 4); zip.append(name);
    let central = zip.len - dir;
    zip.append("PK\x05\x06\0\0\0\0\x01\0\x01\0"); le(zip, central, 4); le(zip, dir, 4); le(zip, 0, 2);
    out.clear(); out.append(zip); return true;
}
