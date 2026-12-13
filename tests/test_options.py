"""Offered answers with a line about each and the advised one (cards of Orca, questions of Claude)."""
import unittest
from otok import load

w = load("watch")
U = "11111111-2222-3333-4444-555555555555"


@unittest.skipUnless(hasattr(w, "extras"), "otok bez opisa uz odgovore")
class Options(unittest.TestCase):
    def test_notes_and_advised(self):
        got = w.extras([{"label": "A", "description": "prvi\n**red**"}, {"label": "B (Recommended)"}, "C"])
        self.assertEqual(got, {"notes": ["prvi red", "", ""], "best": 1})

    def test_none_advised_and_long(self):
        got = w.extras([{"label": "A", "description": "x" * 2000}, {"label": "B"}])
        self.assertEqual((got["best"], len(got["notes"][0])), (-1, getattr(w, "NOTE", 140)))

    def test_empty_label_keeps_them_aligned(self):
        got = w.extras([{"label": "", "description": "ne"}, {"label": "Da (preporučeno)", "description": "da"}])
        self.assertEqual(got, {"notes": ["da"], "best": 0})

    def test_card(self):
        q = {"ask": {"questions": [{"prompt": "Koja?", "options": [{"label": "Plava", "description": "mirna"}, {"label": "Siva (Recommended)"}]}]}}
        j = list(w.read_items([{"status": "needs_you", "uid": "u", "owner": {"name": "Dizajner"}, "question": q, "chat": {"id": U}}]).values())[0]
        self.assertEqual((j["options"], j["notes"], j["best"]), (["Plava", "Siva"], ["mirna", ""], 1))

    def test_written_out(self):
        j = list(w.read_items([{"status": "needs_you", "uid": "u", "question": {"text": "Koja?\n- Plava (preporučeno)\n- Siva"}}]).values())[0]
        self.assertEqual((j["options"], j["best"]), (["Plava", "Siva"], 0))


if __name__ == "__main__":
    unittest.main()
