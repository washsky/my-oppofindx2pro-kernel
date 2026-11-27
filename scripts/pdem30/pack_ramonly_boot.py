#!/usr/bin/env python3
"""Repack Android boot header v2 with a replacement kernel and optional ramdisk."""
import argparse, hashlib, struct
from pathlib import Path

def align(value, page):
    return (value + page - 1) // page * page

def u32(buf, off):
    return struct.unpack_from('<I', buf, off)[0]

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('stock_partition', type=Path)
    ap.add_argument('kernel', type=Path)
    ap.add_argument('output', type=Path)
    ap.add_argument('--ramdisk', type=Path,
                    help='replacement ramdisk blob (otherwise preserve stock)')
    ap.add_argument('--extra-cmdline', default='')
    args = ap.parse_args()
    stock = args.stock_partition.read_bytes()
    kernel = args.kernel.read_bytes()
    if stock[:8] != b'ANDROID!':
        raise SystemExit('stock boot partition has no ANDROID! header')
    ks, ka, rs, ra, ss, sa, tags, page, hv, osv = struct.unpack_from('<10I', stock, 8)
    if hv != 2 or page < 2048 or page & (page - 1):
        raise SystemExit(f'unsupported boot header: version={hv}, page={page}')
    header_size = u32(stock, 1644)
    rec_size = u32(stock, 1632)
    dtb_size = u32(stock, 1648)
    if header_size < 1660:
        raise SystemExit(f'invalid v2 header_size={header_size}')
    old_kernel_off = page
    old_ramdisk_off = align(old_kernel_off + ks, page)
    old_second_off = align(old_ramdisk_off + rs, page)
    if old_second_off + ss > len(stock):
        raise SystemExit('stock second segment exceeds partition')
    second = stock[old_second_off:old_second_off + ss]
    old_rec_off = struct.unpack_from('<Q', stock, 1636)[0]
    if rec_size:
        if old_rec_off == 0 or old_rec_off + rec_size > len(stock):
            raise SystemExit('invalid recovery_dtbo range')
        rec = stock[old_rec_off:old_rec_off + rec_size]
        old_dtb_off = align(old_rec_off + rec_size, page)
    else:
        rec = b''
        old_dtb_off = align(old_second_off + ss, page)
    if dtb_size and old_dtb_off + dtb_size > len(stock):
        raise SystemExit('stock DTB exceeds partition')
    ramdisk = (args.ramdisk.read_bytes() if args.ramdisk else
               stock[old_ramdisk_off:old_ramdisk_off + rs])
    dtb = stock[old_dtb_off:old_dtb_off + dtb_size]
    if dtb_size and dtb[:4] != bytes.fromhex('d00dfeed'):
        raise SystemExit('stock DTB magic is invalid')
    header = bytearray(stock[:page])
    struct.pack_into('<I', header, 8, len(kernel))
    struct.pack_into('<I', header, 16, len(ramdisk))
    extra = header[608:1632].split(b'\0', 1)[0].decode('ascii', 'strict')
    extra_tokens = extra.split()
    for token in args.extra_cmdline.split():
        if token not in extra_tokens:
            extra_tokens.append(token)
    extra_bytes = ' '.join(extra_tokens).encode('ascii')
    if len(extra_bytes) >= 1024:
        raise SystemExit('extra_cmdline exceeds 1023 bytes')
    header[608:1632] = extra_bytes + b'\0' + bytes(1023 - len(extra_bytes))
    new_kernel_off = page
    new_ramdisk_off = align(new_kernel_off + len(kernel), page)
    new_second_off = align(new_ramdisk_off + len(ramdisk), page)
    new_rec_off = align(new_second_off + len(second), page) if rec else 0
    new_dtb_off = align((new_rec_off + len(rec)) if rec else (new_second_off + len(second)), page)
    if rec:
        struct.pack_into('<Q', header, 1636, new_rec_off)
    # Android mkbootimg v2 image ID: SHA1(data || little-endian size) per component.
    digest = hashlib.sha1()
    for part in (kernel, ramdisk, second, rec, dtb):
        digest.update(part)
        digest.update(struct.pack('<I', len(part)))
    header[576:608] = digest.digest() + bytes(12)
    image = bytearray(header)
    def append_at(offset, payload):
        if len(image) > offset:
            raise SystemExit(f'overlap before section at {offset}')
        image.extend(bytes(offset - len(image)))
        image.extend(payload)
    append_at(new_kernel_off, kernel)
    append_at(new_ramdisk_off, ramdisk)
    append_at(new_second_off, second)
    if rec:
        append_at(new_rec_off, rec)
    append_at(new_dtb_off, dtb)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(image)
    if len(image) > len(stock):
        raise SystemExit(f'packed image {len(image)} exceeds stock partition {len(stock)}')
    # Reparse critical fields and byte-compare preserved payloads.
    out = args.output.read_bytes()
    assert out[:8] == b'ANDROID!'
    assert u32(out, 8) == len(kernel)
    assert out[new_ramdisk_off:new_ramdisk_off + len(ramdisk)] == ramdisk
    assert out[new_dtb_off:new_dtb_off + len(dtb)] == dtb
    print(f'header_version={hv} page_size={page} header_size={header_size}')
    print(f'kernel={len(kernel)} ramdisk={len(ramdisk)} second={len(second)} recovery_dtbo={len(rec)} dtb={len(dtb)}')
    print(f'new_ramdisk_offset={new_ramdisk_off} new_dtb_offset={new_dtb_off}')
    print(f'extra_cmdline={extra_bytes.decode()}')
    print(f'image_bytes={len(image)} stock_partition_bytes={len(stock)}')
    print(f'image_id_sha1={digest.hexdigest()}')

if __name__ == '__main__':
    main()
