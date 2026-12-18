"""notify.sh: the text of the banner reaches notify-send as it is written (the banner reads markup)."""
import os
import stat
import subprocess
import tempfile
import unittest
from otok import DIR


class Notify(unittest.TestCase):
    def sent(self, text):
        with tempfile.TemporaryDirectory() as tmp:
            out = tmp + "/args"
            stub = tmp + "/notify-send"
            with open(stub, "w") as f:
                f.write('#!/bin/sh\nfor a in "$@"; do printf "%s\\n" "$a"; done > "' + out + '"\n')
            os.chmod(stub, os.stat(stub).st_mode | stat.S_IXUSR)
            subprocess.run(["bash", DIR + "/notify.sh", "Naslov", text, "claude"], env={"HOME": tmp, "PATH": tmp + ":/usr/bin:/bin"}, timeout=10)
            with open(out) as f:
                return f.read().split("\n")[-2]  # the last argument is the text

    def test_the_markup_characters_become_entities(self):
        self.assertEqual(self.sent("a < b & c > d"), "a &lt; b &amp; c &gt; d")

    def test_an_entity_already_in_the_text_is_not_left_as_it_is(self):
        self.assertEqual(self.sent("&amp; <b>"), "&amp;amp; &lt;b&gt;")


if __name__ == "__main__":
    unittest.main()
