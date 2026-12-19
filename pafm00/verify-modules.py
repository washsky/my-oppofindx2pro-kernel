#!/usr/bin/env python3
"""Compare rebuilt ARM64 code and imported symbol CRCs against a local V7.3 archive."""
import argparse
import hashlib
from pathlib import Path
import struct
import subprocess

here = Path(__file__).resolve().parent
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("archive", type=Path, help="directory of original signed modules")
parser.add_argument("wlan", type=Path, help="wlan.ko printed by ./build.sh wlan")
args = parser.parse_args()


def section(path, name):
    data = subprocess.check_output([
        "aarch64-linux-gnu-objcopy", "-O", "binary", "-j", name, str(path), "/dev/stdout"
    ])
    if not data:
        raise ValueError(f"{path} has no {name} data")
    return data


def imports(path):
    # Linux 4.9 arm64 struct modversion_info is 64 bytes.
    return sorted(struct.iter_unpack("<Q56s", section(path, "__versions")))


for line in (here / "modules.sha256").read_text().splitlines():
    digest, name = line.split()
    original = args.archive / name
    if hashlib.sha256(original.read_bytes()).hexdigest() != digest:
        raise SystemExit(f"{name} archive SHA-256 mismatch")
    if name == "qca_cld3_wlan.ko":
        built = args.wlan
    else:
        built, = (here.parent / "out/pafm00/techpack/audio").rglob(name)
    symbols = imports(original)
    if imports(built) != symbols:
        raise SystemExit(f"{name} symbol CRC mismatch")
    if section(original, ".text") != section(built, ".text"):
        raise SystemExit(f"{name} .text mismatch")
    print(f"{name} OK ({len(symbols)} imports, identical .text)")
