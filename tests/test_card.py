import json, tempfile, unittest
from otok import load

w = load("watch")


def user(c, **k):
    return dict({"type": "user", "message": {"content": c}}, **k)


def use(i, name, **given):
    return {"type": "assistant", "message": {"content": [{"type": "tool_use", "id": i, "name": name, "input": given}]}}


def result(i, text="ok", error=False):
    return user([{"type": "tool_result", "tool_use_id": i, "content": text, "is_error": error}])


@unittest.skipUnless(hasattr(w, "turn_facts"), "ova verzija otoka nema podatke na kartici")
class TurnFacts(unittest.TestCase):
    def facts(self, *rows):
        with tempfile.NamedTemporaryFile("w", suffix=".jsonl") as f:
            f.write("\n".join(r if isinstance(r, str) else json.dumps(r) for r in rows))
            f.flush()
            return w.turn_facts(f.name)

    def test_files_once_each_and_tests(self):
        self.assertEqual(self.facts(
            user("popravi"), use("1", "Edit", file_path="/p/a.py"), result("1"), use("2", "Edit", file_path="/p/a.py"), result("2"),
            use("3", "Write", file_path="/p/b.py"), result("3"), use("4", "Bash", command="python3 -m unittest"),
            result("4", "..\nRan 72 tests in 3.9s\n\nOK")), "2 datoteke · testovi prošli (72)")

    def test_only_the_last_turn(self):
        self.assertEqual(self.facts(user("prvo"), use("1", "Edit", file_path="/p/a"), result("1"),
                                    user([{"type": "text", "text": "drugo"}]), use("2", "Edit", file_path="/p/b"), result("2")), "1 datoteka")

    def test_failed_edit_and_scratch_files_do_not_count(self):
        self.assertEqual(self.facts(user("x"), use("1", "Edit", file_path="/p/a"), result("1", "no", True),
                                    use("2", "Write", file_path="/tmp/s/x"), result("2")), "")

    def test_failing_tests_even_with_exit_0(self):
        self.assertEqual(self.facts(user("x"), use("1", "Bash", command="npm test | tail"), result("1", "3 failed, 9 passed")), "testovi padaju")

    def test_unclear_output_says_nothing(self):
        self.assertEqual(self.facts(user("x"), use("1", "Bash", command="pytest -q"), result("1", "bash: pytest: not found", True)), "")

    def test_a_note_from_the_background_does_not_start_a_turn(self):
        self.assertEqual(self.facts(user("x"), use("1", "Edit", file_path="/p/a"), result("1"),
                                    user("gotov", origin={"kind": "task-notification"})), "1 datoteka")

    def test_start_not_found_and_broken_lines(self):
        self.assertEqual(self.facts(use("1", "Edit", file_path="/p/a"), result("1")), "")
        self.assertEqual(self.facts("{", "5", user("x"), use("1", "Edit", file_path="/p/a"), result("1")), "1 datoteka")
        self.assertEqual(w.turn_facts("/nema/toga"), "")

    def test_plural(self):
        self.assertEqual([w.files_text(n) for n in (1, 2, 5, 11, 12, 21, 22)],
                         ["1 datoteka", "2 datoteke", "5 datoteka", "11 datoteka", "12 datoteka", "21 datoteka", "22 datoteke"])


if __name__ == "__main__":
    unittest.main()
