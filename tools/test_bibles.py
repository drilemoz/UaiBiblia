import unittest
from bibles import parse,validate
class ConverterTest(unittest.TestCase):
    def test_parse(self):
        b=parse('GEN 1:1 No princípio.\nGEN 1:2 A terra.\nJHN 1:1 Texto.\n')
        self.assertEqual(b[0]['chapters'][0]['verses'][0]['text'],'No princípio.')
        self.assertEqual(b[1]['code'],'JHN')
    def test_duplicate(self):
        with self.assertRaises(ValueError):parse('GEN 1:1 A\nGEN 1:1 B')
    def test_incomplete(self):
        with self.assertRaises(AssertionError):validate(parse('GEN 1:1 A'))

class DownloadTest(unittest.TestCase):
    def test_aligned_range(self):
        from bibles import parse_corpus
        b=parse_corpus('GEN 1:1\nGEN 1:2\nGEN 1:3\nGEN 1:4\n','Texto unido\n<range>\n\nOutro\n')
        self.assertEqual(b[0]['chapters'][0]['verses'],[{'number':'1-2','text':'Texto unido'},{'number':'4','text':'Outro'}])
    def test_misalignment(self):
        from bibles import parse_corpus
        with self.assertRaises(ValueError):parse_corpus('GEN 1:1\nGEN 1:2','Texto')
    def test_orphan_range(self):
        from bibles import parse_corpus
        with self.assertRaises(ValueError):parse_corpus('GEN 1:1','<range>')
    def test_http403_fallback(self):
        from bibles import acquire
        from unittest.mock import patch
        from urllib.error import HTTPError
        with patch('bibles.fetch',side_effect=[HTTPError('https://example.com',403,'Forbidden',None,None),b'zip']),patch('bibles.parse_archive',return_value=['valid']):
            books,url,digest,aligned=acquire('bl','porbr2018')
        self.assertEqual(books,['valid']);self.assertIn('ebible.org',url);self.assertFalse(aligned)
    def test_reject_incomplete_archive(self):
        from bibles import parse_archive
        import io,zipfile
        buf=io.BytesIO()
        with zipfile.ZipFile(buf,'w') as z:z.writestr('bible.vpl','GEN 1:1 Texto')
        with self.assertRaises(ValueError):parse_archive(buf.getvalue())
    def test_optional_failure_does_not_block(self):
        from bibles import build
        from unittest.mock import patch
        import tempfile,pathlib
        with tempfile.TemporaryDirectory() as tmp,patch('bibles.ROOT',pathlib.Path(tmp)),patch('bibles.acquire',side_effect=[([], 'url','sha',False),RuntimeError('403')]),patch('bibles.validate',return_value=31000):
            build();self.assertTrue((pathlib.Path(tmp)/'assets/bl.json').exists());self.assertFalse((pathlib.Path(tmp)/'release-data/bpm.json').exists())
