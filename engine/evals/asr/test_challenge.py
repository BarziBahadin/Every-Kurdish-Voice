import unittest
import challenge

def clips(*pairs):
    return [{"source": "s", "row": i, "reference": r, "prediction": p} for i, (r, p) in enumerate(pairs)]

class Card(unittest.TestCase):
    def test_cer_and_wer_per_variety_use_total_edits(self):
        # "ab cd" vs "ab cx": 1 of 5 chars, 1 of 2 words; "ef" vs "": 2 chars, 1 word.
        row = challenge.card({"Sorani": clips(("ab cd", "ab cx"), ("ef", ""))}, {})["varieties"]["Sorani"]
        self.assertAlmostEqual(row["cer"], 3 / 7)
        self.assertAlmostEqual(row["wer"], 2 / 3)

    def test_weakest_variety_has_the_highest_cer(self):
        got = challenge.card({"Sorani": clips(("abcd", "abcx")),
                              "Hawrami": clips(("abcd", "axxx")),
                              "Kurmanji": clips(("abcd", "abcd"))}, {})
        self.assertEqual(got["weakest"], "Hawrami")

    def test_speed_passes_at_the_limits_and_fails_above(self):
        bench = {"Sorani": {"first_word_ms": 300, "final_ms": 800, "rtf": 0.3},
                 "Kurmanji": {"first_word_ms": 301, "final_ms": 801, "rtf": 0.31}}
        got = challenge.card({"Sorani": clips(("a", "a")), "Kurmanji": clips(("a", "a"))}, bench)["varieties"]
        self.assertEqual([got["Sorani"][k] for k in ("first_word_pass", "final_pass", "rtf_pass")], [True] * 3)
        self.assertEqual([got["Kurmanji"][k] for k in ("first_word_pass", "final_pass", "rtf_pass")], [False] * 3)

    def test_unmeasured_speed_is_neither_pass_nor_fail(self):
        got = challenge.card({"Hawrami": clips(("a", "a"))}, {})["varieties"]["Hawrami"]
        self.assertIsNone(got["final_ms"])
        self.assertIsNone(got["final_pass"])

    def test_outputs_must_cover_exactly_the_frozen_set(self):
        frozen = [{"source": "s", "row": "0", "reference": "a"}, {"source": "s", "row": "1", "reference": "b"}]
        challenge.check_set("Sorani", clips(("a", "x"), ("b", "y")), frozen)
        with self.assertRaises(ValueError):
            challenge.check_set("Sorani", clips(("a", "x")), frozen)
        with self.assertRaises(ValueError):
            challenge.check_set("Sorani", clips(("a", "x"), ("changed", "y")), frozen)

if __name__ == "__main__":
    unittest.main()
