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
