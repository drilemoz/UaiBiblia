"""Check Flutter APK ABI contents before releasing all four variants."""
import sys
from pathlib import Path
from zipfile import ZipFile

ABIS = frozenset({'armeabi-v7a', 'arm64-v8a', 'x86_64'})


def verify_apk(path, expected):
    with ZipFile(path) as archive:
        names = set(archive.namelist())
        actual = {name.split('/')[1] for name in names
                  if name.startswith('lib/') and name.endswith('.so')
                  and len(name.split('/')) == 3}
        if actual != set(expected):
            raise ValueError(f'{path.name}: expected ABIs {sorted(expected)}, found {sorted(actual)}')
        for abi in expected:
            for lib in ('libapp.so', 'libflutter.so'):
                if f'lib/{abi}/{lib}' not in names:
                    raise ValueError(f'{path.name}: missing {abi}/{lib}')


def verify_release(folder, tag):
    variants = {'universal': ABIS, **{abi: {abi} for abi in sorted(ABIS)}}
    files = {f'UaiBiblia-{tag}-{variant}.apk': abis for variant, abis in variants.items()}
    if {p.name for p in folder.glob('*.apk')} != set(files):
        raise ValueError('Release must contain exactly the four expected APKs')
    for name, expected in files.items():
        verify_apk(folder / name, expected)
        print(f'OK: {name} ({", ".join(sorted(expected))})')


if __name__ == '__main__':
    verify_release(Path(sys.argv[1]), sys.argv[2])
