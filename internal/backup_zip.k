namespace backup_zip;

import std;
import .backup_deflate;

inline fn safe(name: const u8[:]) -> bool {
    if name.len == 0 || name[0] == '/' || contains(name, 92) || contains(name, 0) || contains(name, 58) { return false; }
    for part in split(name, '/') { if part == ".." || part == "." || part.len == 0 { return false; } }
    return !ends_with(name, "/");
}

const CRC_LUT: u32[256] = [
    0x00000000, 0x77073096, 0xee0e612c, 0x990951ba, 0x076dc419, 0x706af48f, 0xe963a535, 0x9e6495a3,
    0x0edb8832, 0x79dcb8a4, 0xe0d5e91e, 0x97d2d988, 0x09b64c2b, 0x7eb17cbd, 0xe7b82d07, 0x90bf1d91,
    0x1db71064, 0x6ab020f2, 0xf3b97148, 0x84be41de, 0x1adad47d, 0x6ddde4eb, 0xf4d4b551, 0x83d385c7,
    0x136c9856, 0x646ba8c0, 0xfd62f97a, 0x8a65c9ec, 0x14015c4f, 0x63066cd9, 0xfa0f3d63, 0x8d080df5,
    0x3b6e20c8, 0x4c69105e, 0xd56041e4, 0xa2677172, 0x3c03e4d1, 0x4b04d447, 0xd20d85fd, 0xa50ab56b,
    0x35b5a8fa, 0x42b2986c, 0xdbbbc9d6, 0xacbcf940, 0x32d86ce3, 0x45df5c75, 0xdcd60dcf, 0xabd13d59,
    0x26d930ac, 0x51de003a, 0xc8d75180, 0xbfd06116, 0x21b4f4b5, 0x56b3c423, 0xcfba9599, 0xb8bda50f,
    0x2802b89e, 0x5f058808, 0xc60cd9b2, 0xb10be924, 0x2f6f7c87, 0x58684c11, 0xc1611dab, 0xb6662d3d,
    0x76dc4190, 0x01db7106, 0x98d220bc, 0xefd5102a, 0x71b18589, 0x06b6b51f, 0x9fbfe4a5, 0xe8b8d433,
    0x7807c9a2, 0x0f00f934, 0x9609a88e, 0xe10e9818, 0x7f6a0dbb, 0x086d3d2d, 0x91646c97, 0xe6635c01,
    0x6b6b51f4, 0x1c6c6162, 0x856530d8, 0xf262004e, 0x6c0695ed, 0x1b01a57b, 0x8208f4c1, 0xf50fc457,
    0x65b0d9c6, 0x12b7e950, 0x8bbeb8ea, 0xfcb9887c, 0x62dd1ddf, 0x15da2d49, 0x8cd37cf3, 0xfbd44c65,
    0x4db26158, 0x3ab551ce, 0xa3bc0074, 0xd4bb30e2, 0x4adfa541, 0x3dd895d7, 0xa4d1c46d, 0xd3d6f4fb,
    0x4369e96a, 0x346ed9fc, 0xad678846, 0xda60b8d0, 0x44042d73, 0x33031de5, 0xaa0a4c5f, 0xdd0d7cc9,
    0x5005713c, 0x270241aa, 0xbe0b1010, 0xc90c2086, 0x5768b525, 0x206f85b3, 0xb966d409, 0xce61e49f,
    0x5edef90e, 0x29d9c998, 0xb0d09822, 0xc7d7a8b4, 0x59b33d17, 0x2eb40d81, 0xb7bd5c3b, 0xc0ba6cad,
    0xedb88320, 0x9abfb3b6, 0x03b6e20c, 0x74b1d29a, 0xead54739, 0x9dd277af, 0x04db2615, 0x73dc1683,
    0xe3630b12, 0x94643b84, 0x0d6d6a3e, 0x7a6a5aa8, 0xe40ecf0b, 0x9309ff9d, 0x0a00ae27, 0x7d079eb1,
    0xf00f9344, 0x8708a3d2, 0x1e01f268, 0x6906c2fe, 0xf762575d, 0x806567cb, 0x196c3671, 0x6e6b06e7,
    0xfed41b76, 0x89d32be0, 0x10da7a5a, 0x67dd4acc, 0xf9b9df6f, 0x8ebeeff9, 0x17b7be43, 0x60b08ed5,
    0xd6d6a3e8, 0xa1d1937e, 0x38d8c2c4, 0x4fdff252, 0xd1bb67f1, 0xa6bc5767, 0x3fb506dd, 0x48b2364b,
    0xd80d2bda, 0xaf0a1b4c, 0x36034af6, 0x41047a60, 0xdf60efc3, 0xa867df55, 0x316e8eef, 0x4669be79,
    0xcb61b38c, 0xbc66831a, 0x256fd2a0, 0x5268e236, 0xcc0c7795, 0xbb0b4703, 0x220216b9, 0x5505262f,
    0xc5ba3bbe, 0xb2bd0b28, 0x2bb45a92, 0x5cb36a04, 0xc2d7ffa7, 0xb5d0cf31, 0x2cd99e8b, 0x5bdeae1d,
    0x9b64c2b0, 0xec63f226, 0x756aa39c, 0x026d930a, 0x9c0906a9, 0xeb0e363f, 0x72076785, 0x05005713,
    0x95bf4a82, 0xe2b87a14, 0x7bb12bae, 0x0cb61b38, 0x92d28e9b, 0xe5d5be0d, 0x7cdcefb7, 0x0bdbdf21,
    0x86d3d2d4, 0xf1d4e242, 0x68ddb3f8, 0x1fda836e, 0x81be16cd, 0xf6b9265b, 0x6fb077e1, 0x18b74777,
    0x88085ae6, 0xff0f6a70, 0x66063bca, 0x11010b5c, 0x8f659eff, 0xf862ae69, 0x616bffd3, 0x166ccf45,
    0xa00ae278, 0xd70dd2ee, 0x4e048354, 0x3903b3c2, 0xa7672661, 0xd06016f7, 0x4969474d, 0x3e6e77db,
    0xaed16a4a, 0xd9d65adc, 0x40df0b66, 0x37d83bf0, 0xa9bcae53, 0xdebb9ec5, 0x47b2cf7f, 0x30b5ffe9,
    0xbdbdf21c, 0xcabac28a, 0x53b39330, 0x24b4a3a6, 0xbad03605, 0xcdd70693, 0x54de5729, 0x23d967bf,
    0xb3667a2e, 0xc4614ab8, 0x5d681b02, 0x2a6f2b94, 0xb40bbe37, 0xc30c8ea1, 0x5a05df1b, 0x2d02ef8d,
];

const FIX_CODE: u16[288] = [
    12, 140, 76, 204, 44, 172, 108, 236, 28, 156, 92, 220, 60, 188, 124, 252,
    2, 130, 66, 194, 34, 162, 98, 226, 18, 146, 82, 210, 50, 178, 114, 242,
    10, 138, 74, 202, 42, 170, 106, 234, 26, 154, 90, 218, 58, 186, 122, 250,
    6, 134, 70, 198, 38, 166, 102, 230, 22, 150, 86, 214, 54, 182, 118, 246,
    14, 142, 78, 206, 46, 174, 110, 238, 30, 158, 94, 222, 62, 190, 126, 254,
    1, 129, 65, 193, 33, 161, 97, 225, 17, 145, 81, 209, 49, 177, 113, 241,
    9, 137, 73, 201, 41, 169, 105, 233, 25, 153, 89, 217, 57, 185, 121, 249,
    5, 133, 69, 197, 37, 165, 101, 229, 21, 149, 85, 213, 53, 181, 117, 245,
    13, 141, 77, 205, 45, 173, 109, 237, 29, 157, 93, 221, 61, 189, 125, 253,
    19, 275, 147, 403, 83, 339, 211, 467, 51, 307, 179, 435, 115, 371, 243, 499,
    11, 267, 139, 395, 75, 331, 203, 459, 43, 299, 171, 427, 107, 363, 235, 491,
    27, 283, 155, 411, 91, 347, 219, 475, 59, 315, 187, 443, 123, 379, 251, 507,
    7, 263, 135, 391, 71, 327, 199, 455, 39, 295, 167, 423, 103, 359, 231, 487,
    23, 279, 151, 407, 87, 343, 215, 471, 55, 311, 183, 439, 119, 375, 247, 503,
    15, 271, 143, 399, 79, 335, 207, 463, 47, 303, 175, 431, 111, 367, 239, 495,
    31, 287, 159, 415, 95, 351, 223, 479, 63, 319, 191, 447, 127, 383, 255, 511,
    0, 64, 32, 96, 16, 80, 48, 112, 8, 72, 40, 104, 24, 88, 56, 120,
    4, 68, 36, 100, 20, 84, 52, 116, 3, 131, 67, 195, 35, 163, 99, 227,
];

const FIX_LEN: u8[288] = [
    8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8,
    8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8,
    8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8,
    8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8,
    8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8,
    8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8,
    8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8,
    8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8,
    8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8,
    9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9,
    9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9,
    9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9,
    9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9,
    9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9,
    9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9,
    9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9,
    7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7,
    7, 7, 7, 7, 7, 7, 7, 7, 8, 8, 8, 8, 8, 8, 8, 8,
];

const REV5: u8[32] = [0, 16, 8, 24, 4, 20, 12, 28, 2, 18, 10, 26, 6, 22, 14, 30, 1, 17, 9, 25, 5, 21, 13, 29, 3, 19, 11, 27, 7, 23, 15, 31];

const LEN_BASE: i64[29] = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258];

inline fn update(previous: u32, s: const u8[:]) -> u32 {
    var state: u32 = previous ^ 0xffffffff;
    for c in s { state = (state >> 8) ^ CRC_LUT[(state ^ (c as u32)) & 255]; }
    return state ^ 0xffffffff;
}
inline fn checksum(s: const u8[:]) -> u32 { return update(0, s); }
inline fn verify(s: const u8[:], value: u32) -> bool { return checksum(s) == value; }

inline fn little(b: const u8[:], at: i64, n: i64) -> i64 {
    let s = b[at..at + n];
    var x = 0; for j in n { x = (x << 8) | (s[n - j - 1] as i64); } return x;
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
inline fn valid_extra(raw: const u8[:]) -> bool {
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
inline fn emit(dst: u8[>..]&, w: Writer&, value: i64, width: i64) {
    w.bits |= value << w.n; w.n += width;
    while w.n >= 8 { dst.push(w.bits as! u8); w.bits >>= 8; w.n -= 8; }
}
inline fn symbol(dst: u8[>..]&, w: Writer&, v: i64) {
    emit(dst, w, FIX_CODE[v] as i64, FIX_LEN[v] as i64);
}
inline fn backref(dst: u8[>..]&, w: Writer&, length: i64, distance: i64) {
    var i = 0; while i < 28 && LEN_BASE[i + 1] <= length { i += 1; }
    symbol(dst, w, 257 + i);
    if i >= 8 && i < 28 { emit(dst, w, length - LEN_BASE[i], (i >> 2) - 1); }
    var d = distance - 1; var extra = 0;
    while d >= 4 { d >>= 1; extra += 1; }
    emit(dst, w, REV5[(d + (extra << 1)) & 31] as i64, 5);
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
inline fn le(dst: u8[>..]&, value: i64, n: i64) { for i in n { dst.push((value >> (8 * i)) as! u8); } }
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
