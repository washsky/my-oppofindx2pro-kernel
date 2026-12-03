#!/usr/bin/env python3
"""Package the audited external modules and VINTF adaptation as one Magisk zip."""
import argparse
import hashlib
import importlib.util
import shutil
import zipfile
from pathlib import Path, PurePosixPath

MANIFEST_SHA = 'd56d85665ab9e96d111fc5cdb40bb00513f91c27a41c761316deb54eed8525ad'

def digest(path):
    return hashlib.file_digest(path.open('rb'), 'sha256').hexdigest()

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('audio_wifi', type=Path, help='Audited v2 payload directory, not the old #9 payload')
    ap.add_argument('matrix', type=Path, help='Original unadapted framework matrix')
    ap.add_argument('output', type=Path, help='New output directory')
    args = ap.parse_args()
    manifest = args.audio_wifi / 'SHA256SUMS'
    if digest(manifest) != MANIFEST_SHA:
        raise ValueError('Unknown audio/WLAN payload manifest')
    for line in manifest.read_text().splitlines():
        sha, name = line.split(None, 1)
        relative = PurePosixPath(name.strip())
        if relative.is_absolute() or '..' in relative.parts:
            raise ValueError('Unsafe manifest path')
        if digest(args.audio_wifi / relative) != sha:
            raise ValueError(f'Payload checksum mismatch: {relative}')
    spec = importlib.util.spec_from_file_location('vintf_adapter', Path(__file__).with_name('prepare-vintf-droidspaces.py'))
    adapter = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(adapter)
    matrix = adapter.adapt(args.matrix.read_bytes())
    args.output.mkdir(parents=True, exist_ok=False)
    templates = Path(__file__).with_name('kernel11-support')
    for source in templates.iterdir():
        shutil.copyfile(source, args.output / source.name)
    for directory in ('audio', 'wlan'):
        shutil.copytree(args.audio_wifi / directory, args.output / directory)
    for filename in ('modules.load', 'load-modules.sh'):
        shutil.copyfile(args.audio_wifi / filename, args.output / filename)
    (args.output / 'matrix.xml').write_bytes(matrix)
    (args.output / 'matrix.sha256').write_text(f'{hashlib.sha256(matrix).hexdigest()}  matrix.xml\n')
    # Reuse the tested adapter, but keep its log within the unified boot log.
    source = Path(__file__).with_name('vintf-droidspaces') / 'post-fs-data.sh'
    apply = source.read_text().replace('LOG="$MODDIR/status.log"\nexec >"$LOG" 2>&1\n', '')
    (args.output / 'apply-vintf.sh').write_text(apply)
    (args.output / 'skip_mount').touch()
    files = sorted(p for p in args.output.rglob('*') if p.is_file() and p.name != 'customize.sh')
    (args.output / 'PAYLOAD.sha256').write_text(''.join(f'{digest(p)}  {p.relative_to(args.output).as_posix()}\n' for p in files))
    archive = args.output.with_suffix('.zip')
    with zipfile.ZipFile(archive, 'w', zipfile.ZIP_DEFLATED) as bundle:
        for item in sorted(args.output.rglob('*')):
            if item.is_file():
                bundle.write(item, item.relative_to(args.output).as_posix())
    print(f'{archive}: sha256={digest(archive)}')

if __name__ == '__main__':
    main()
