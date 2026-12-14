"""pending.py: work that waits in the project folders (Na čekanju, Damir, 14.12.2026.)."""
import os
import subprocess
import tempfile
import unittest
from otok import load

p = load("pending")
ENV = dict(os.environ, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@t", GIT_COMMITTER_NAME="t", GIT_COMMITTER_EMAIL="t@t",
           GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_NOSYSTEM="1")


def git(cwd, *args):
    subprocess.run(["git", "-C", cwd, *args], check=True, capture_output=True, env=ENV)


def write(path, text):
    with open(path, "w") as f:
        f.write(text)


class Pending(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = self.tmp.name
        self.origin = os.path.join(self.root, ".origin")
        os.makedirs(self.origin)
        git(self.origin, "init", "-q", "-b", "main")
        write(os.path.join(self.origin, "a.txt"), "a\n")
        git(self.origin, "add", ".")
        git(self.origin, "commit", "-q", "-m", "a")

    def tearDown(self):
        self.tmp.cleanup()

    def clone(self, name):
        path = os.path.join(self.root, name)
        git(self.root, "clone", "-q", self.origin, path)
        return path

    def test_clean_main_waits_for_nothing(self):
        self.clone("otok")
        self.assertEqual(p.scan(self.root), [])

    def test_changes_not_committed_are_counted(self):
        path = self.clone("otok")
        write(os.path.join(path, "a.txt"), "b\n")
        write(os.path.join(path, "novo.txt"), "c\n")
        (row,) = p.scan(self.root)
        self.assertEqual((row["dir"], row["kind"], row["count"], row["branch"], row["repo"]), ("otok", "dirty", 2, "main", ".origin"))
        self.assertGreater(row["since"], 0)

    def test_a_branch_with_its_own_commits_waits(self):
        path = self.clone("otok-m1")
        git(path, "checkout", "-q", "-b", "mediji-m1")
        write(os.path.join(path, "m.txt"), "m\n")
        git(path, "add", ".")
        git(path, "commit", "-q", "-m", "m")
        (row,) = p.scan(self.root)
        self.assertEqual((row["kind"], row["branch"]), ("branch", "mediji-m1"))

    def test_a_branch_merged_by_squash_does_not_wait(self):
        path = self.clone("otok-m1")
        git(path, "checkout", "-q", "-b", "mediji-m1")
        write(os.path.join(path, "m.txt"), "m\n")
        git(path, "add", ".")
        git(path, "commit", "-q", "-m", "m")
        write(os.path.join(self.origin, "m.txt"), "m\n")  # the same change, squashed into main
        git(self.origin, "add", ".")
        git(self.origin, "commit", "-q", "-m", "squash")
        git(path, "fetch", "-q")
        self.assertEqual(p.scan(self.root), [])

    def test_a_branch_with_odd_file_names_still_waits(self):
        # Names git would quote (č) or read as a pattern (*) must not make it look merged.
        for name in ("čšđ.txt", "a*.txt"):
            path = self.clone("otok-" + str(len(name)))
            git(path, "checkout", "-q", "-b", "f")
            write(os.path.join(path, name), "x\n")
            git(path, "add", ".")
            git(path, "commit", "-q", "-m", "f")
        self.assertEqual(sorted(r["kind"] for r in p.scan(self.root)), ["branch", "branch"])

    def test_a_branch_without_own_commits_does_not_wait(self):
        path = self.clone("otok")
        git(path, "checkout", "-q", "-b", "prazna")
        self.assertEqual(p.scan(self.root), [])

    def test_hidden_folders_and_folders_without_git_are_left_out(self):
        os.makedirs(os.path.join(self.root, "nije-git"))
        self.assertEqual(p.scan(self.root), [])
        self.assertEqual(p.scan(os.path.join(self.root, "nema")), [])


if __name__ == "__main__":
    unittest.main()
