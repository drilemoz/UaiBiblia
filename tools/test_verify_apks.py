import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile
from verify_apks import ABIS, verify_apk, verify_release


class ApkChecks(unittest.TestCase):
    def make_apk(self, path, abis, missing=None):
        with ZipFile(path, 'w') as archive:
            for abi in abis:
                for lib in ('libapp.so', 'libflutter.so'):
                    if lib != missing:
                        archive.writestr(f'lib/{abi}/{lib}', b'test')

    def test_four_variants(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            for variant in ABIS | {'universal'}:
                self.make_apk(folder / f'UaiBiblia-test-{variant}.apk', ABIS if variant == 'universal' else {variant})
            verify_release(folder, 'test')

    def test_wrong_abi(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'bad.apk'
            self.make_apk(path, {'arm64-v8a'})
            with self.assertRaises(ValueError):
                verify_apk(path, {'armeabi-v7a'})

    def test_missing_library(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'bad.apk'
            self.make_apk(path, ABIS, missing='libflutter.so')
            with self.assertRaises(ValueError):
                verify_apk(path, ABIS)

    def test_missing_variants(self):
        with tempfile.TemporaryDirectory() as tmp:
            with self.assertRaises(ValueError):
                verify_release(Path(tmp), 'test')
