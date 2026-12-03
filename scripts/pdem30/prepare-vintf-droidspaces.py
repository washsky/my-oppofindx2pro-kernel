#!/usr/bin/env python3
"""Build a device-specific, reversible Magisk policy adaptation from audited XML."""
import argparse
import hashlib
import re
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

ORIGINAL_SHA = '89dd4d98348834dd14dcc17f4b9a1dfa9691dccf066b6d7c090a0a535350107b'

def adapt(original):
    if hashlib.sha256(original).hexdigest() != ORIGINAL_SHA:
        raise ValueError('Unknown system matrix: refusing stale or different policy')
    text = original.decode('utf-8')
    changes = []
    def replace_kernel(match):
        block = match.group(0)
        kernel = ET.fromstring(block)
        if kernel.attrib != {'version': '4.19.110', 'level': '5'} or kernel.find('conditions') is not None:
            return block
        for option in ('CONFIG_SYSVIPC', 'CONFIG_IP6_NF_NAT'):
            pattern = rf'(<key>{option}</key>\s*<value type="tristate">)n(</value>)'
            block, count = re.subn(pattern, r'\g<1>y\2', block)
            if count != 1:
                raise ValueError(f'Expected exactly one prohibition for {option}')
            changes.append(option)
        return block
    result = re.sub(r'<kernel\b[^>]*>.*?</kernel>', replace_kernel, text, flags=re.S)
    if sorted(changes) != ['CONFIG_IP6_NF_NAT', 'CONFIG_SYSVIPC']:
        raise ValueError(f'Unexpected changes: {changes}')
    ET.fromstring(result)
    # Reversing just these two value edits must recover the entire source file.
    reverse = result
    for option in changes:
        reverse = re.sub(rf'(<key>{option}</key>\s*<value type="tristate">)y(</value>)', r'\g<1>n\2', reverse)
    if reverse != text:
        raise ValueError('Unexpected edits outside the two audited values')
    return result.encode()

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('matrix', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    matrix = adapt(args.matrix.read_bytes())
    args.output.mkdir(parents=True, exist_ok=False)
    templates = Path(__file__).with_name('vintf-droidspaces')
    for source in templates.iterdir():
        (args.output / source.name).write_bytes(source.read_bytes())
    (args.output / 'skip_mount').touch()
    (args.output / 'matrix.xml').write_bytes(matrix)
    digest = hashlib.sha256(matrix).hexdigest()
    (args.output / 'matrix.sha256').write_text(f'{digest}  matrix.xml\n')
    archive = args.output.with_suffix('.zip')
    with zipfile.ZipFile(archive, 'w', zipfile.ZIP_DEFLATED) as bundle:
        for item in sorted(args.output.iterdir()):
            bundle.write(item, item.name)
    print(f'Matrix: {digest}; archive: {archive}')

if __name__ == '__main__':
    main()
