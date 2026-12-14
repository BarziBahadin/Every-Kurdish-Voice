import unittest
from score import normalize

class Normalize(unittest.TestCase):
    def test_arabic_kaf_and_yeh_count_as_kurdish_letters(self):
        self.assertEqual(normalize("كوري ئەڵێى"), "کوری ئەڵێی")

    def test_invisible_marks_are_dropped(self):
        # LRM, RLM, ZWNJ, ZWJ and BOM change no letter, so they count for nothing.
        self.assertEqual(normalize("\u200eکوڕ\u200f و نامە\u200cکان\u200d\ufeff"), "کوڕ و نامەکان")

if __name__ == "__main__":
    unittest.main()
