"""1.72.0: how full a Claude conversation is (the yellow number), and T3 Code as an app of its own."""
import time, json, os, shutil, subprocess, sys, tempfile, unittest
from otok import DIR, load

w = load("watch")
U1 = "11111111-2222-3333-4444-555555555555"
U2 = "66666666-7777-8888-9999-aaaaaaaaaaaa"
SID = "abcdef01-2345-6789-abcd-ef0123456789"


def prompt(text="Napravi to", **kw):
    return json.dumps(dict({"type": "user", "message": {"content": text}}, **kw))


def reply(size, **kw):
    """An answer of Claude whose request had `size` tokens in all (some of it from the cache)"""
    usage = {"input_tokens": 10, "cache_read_input_tokens": size - 110, "cache_creation_input_tokens": 100, "output_tokens": 5}
    return json.dumps(dict({"type": "assistant", "message": {"content": [{"type": "text", "text": "Evo"}], "usage": usage}}, **kw))


BOUNDARY = json.dumps({"type": "system", "subtype": "compact_boundary"})


class Load(unittest.TestCase):
    """The size of the conversation is read as ~/.claude/hooks/puna-glavna.py reads it; only a number leaves the file."""

    def write(self, *lines, name="s.jsonl"):
        d = tempfile.mkdtemp()
        path = os.path.join(d, name)
        with open(path, "w") as f:
            f.write("\n".join(lines) + "\n")
        self.addCleanup(shutil.rmtree, d)
        return path

    def load(self, *lines):
        path = self.write(*lines)
        w.file_doing(path)
        return w.file_load(path)

    def test_the_number_shows_from_80_percent_and_goes_over_100(self):
        for size, shown in ((100_000, 0), (239_000, 0), (240_000, 80), (255_000, 85), (300_000, 100), (312_000, 104)):
            with self.subTest(size=size):
                self.assertEqual(self.load(prompt(), reply(size)), shown)

    def test_a_worker_is_full_at_200000(self):
        for size, shown in ((100_000, 0), (159_000, 0), (160_000, 80), (200_000, 100), (208_000, 104)):
            with self.subTest(size=size):
                self.assertEqual(self.load(prompt("Ti si radna. Napravi to"), reply(size)), shown)

    def test_a_worker_is_known_by_its_first_message_also_with_reminders_before_it(self):
        text = "<system-reminder>pravila</system-reminder>\n<system-reminder>još</system-reminder>\nTi si radna. Radi."
        self.assertEqual(self.load(prompt(text), reply(170_000)), 85)
        self.assertEqual(self.load(prompt("Ti si glavna. Radi."), reply(170_000)), 0)
        self.assertEqual(self.load(prompt("Radi. Ti si radna"), reply(170_000)), 0)  # not the start of it

    T3_INTRO = '[T3 Code: the agent in T3 thread "71d9945f-2d23-4ba4-865b-d2d6fa0f0111" sent this message, not the user.]'
    ACT = "Act as the implementation sub-agent for this task."

    def test_a_worker_is_known_also_behind_the_introduction_of_T3_Code(self):
        for text in (f"{self.T3_INTRO}\n\n{self.ACT}\n\nTi si radna. Radi.",
                     f"<system-reminder>a</system-reminder>\n{self.T3_INTRO}\n<system-reminder>b</system-reminder>\n{self.ACT}\nTi si radna. Radi.",
                     f"{self.ACT}\n\nTi si radna. Radi."):
            with self.subTest(text=text[:40]):
                self.assertEqual(self.load(prompt(text), reply(170_000)), 85)

    def test_the_introduction_of_T3_Code_and_then_glavna_is_not_a_worker(self):
        self.assertEqual(self.load(prompt(f"{self.T3_INTRO}\n\n{self.ACT}\n\nTi si glavna. Radi."), reply(170_000)), 0)
        self.assertEqual(self.load(prompt(f"{self.T3_INTRO}\n\nRadi. Ti si radna."), reply(170_000)), 0)

    def test_many_reminders_before_the_first_message_do_not_slow_it_down(self):
        code = ("import sys; sys.path.insert(0, %r); from otok import load; w = load('watch'); r = '<system-reminder>x</system-reminder>\\n' * 3000; "
                "print(w.is_worker(r + 'Radi bez uvoda.'), w.is_worker(r + 'Ti si radna.'))" % os.path.dirname(os.path.abspath(__file__)))
        try:  # a catastrophic search is not stopped inside the process, so it runs in one that is
            out = subprocess.run([sys.executable, "-B", "-c", code], capture_output=True, text=True, timeout=10).stdout.strip()
        except subprocess.TimeoutExpired:
            self.fail("3000 reminders take more than 10 s")
        self.assertEqual(out, "False True")

    def test_a_first_message_that_is_not_there_yet_does_not_decide_it(self):
        d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, d)
        path = os.path.join(d, "s.jsonl")
        open(path, "w").close()
        w.file_doing(path)
        self.assertEqual(w.file_load(path), 0)
        with open(path, "a") as f:
            f.write(prompt("Ti si radna. Radi.") + "\n" + reply(170_000) + "\n")
        w.file_doing(path)
        self.assertEqual(w.file_load(path), 85)

    def test_a_first_message_written_in_two_parts_is_still_read(self):
        d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, d)
        path = os.path.join(d, "s.jsonl")
        line = prompt("Ti si radna. Radi.")
        with open(path, "w") as f:
            f.write(line[:30])
        w.file_doing(path)
        with open(path, "a") as f:
            f.write(line[30:] + "\n" + reply(170_000) + "\n")
        w.file_doing(path)
        self.assertEqual(w.file_load(path), 85)

    def test_a_file_without_a_first_message_is_not_read_from_its_start_again_and_again(self):
        d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, d)
        path = os.path.join(d, "s.jsonl")
        with open(path, "w") as f:
            f.write(json.dumps({"type": "summary"}) + "\n")
        w.file_doing(path)
        reads = []
        real = w.first_worker
        self.addCleanup(setattr, w, "first_worker", real)
        w.first_worker = lambda p: reads.append(p) or real(p)
        for _ in range(3):
            w.file_doing(path)
        self.assertEqual(reads, [])  # nothing was added: nothing to look at again
        with open(path, "a") as f:
            f.write(prompt("Ti si radna. Radi.") + "\n")
        w.file_doing(path)
        self.assertEqual(len(reads), 1)

    def test_a_first_message_larger_than_the_start_that_is_read_is_still_told_by(self):
        big = "x" * (2 << 20)
        self.assertEqual(self.load(prompt("Ti si radna. " + big), reply(170_000)), 85)
        self.assertEqual(self.load(prompt(big), reply(170_000)), 0)
        reminders = "<system-reminder>pravila</system-reminder>\n" * 3
        self.assertEqual(self.load(prompt(reminders + "Ti si radna. " + big), reply(170_000)), 85)
        # a first message that is still being written is not told by: no answer yet
        path = self.write(prompt("Ti si radna. " + big)[:-10], name="t.jsonl")
        self.assertIsNone(w.first_worker(path))

    def test_a_session_started_by_a_session_is_a_worker(self):
        first = prompt("Task: Napravi to\nBackground (from the session that started this one)")
        self.assertEqual(self.load(first, reply(170_000)), 85)
        self.assertEqual(self.load(prompt("Task: Ti si glavna.\nBackground (from the session that started this one)"), reply(170_000)), 0)

    def test_the_last_answer_counts_and_a_helper_agent_does_not(self):
        self.assertEqual(self.load(prompt(), reply(290_000), reply(250_000)), 83)
        self.assertEqual(self.load(prompt(), reply(250_000), reply(310_000, isSidechain=True)), 83)
        self.assertEqual(self.load(prompt(), reply(310_000, isSidechain=True)), 0)
        self.assertEqual(self.load(prompt(), reply(250_000), prompt("Dalje", isSidechain=True)), 83)

    def test_nothing_is_shown_after_a_compaction_and_before_the_next_answer(self):
        self.assertEqual(self.load(prompt(), reply(280_000), BOUNDARY), 0)
        self.assertEqual(self.load(prompt(), reply(280_000), BOUNDARY, reply(60_000)), 0)
        self.assertEqual(self.load(prompt(), reply(280_000), BOUNDARY, reply(250_000)), 83)

    def test_no_data_is_no_number(self):
        for lines in ([], [prompt()], [prompt(), json.dumps({"type": "assistant", "message": {"content": []}})],
                      [prompt(), json.dumps({"type": "assistant", "message": {"usage": {"input_tokens": 0}}})],
                      [prompt(), json.dumps({"type": "assistant", "message": {"usage": {"input_tokens": "x", "cache_read_input_tokens": None}}})],
                      [prompt(), "not json", "[1, 2]", "null"]):
            with self.subTest(lines=lines):
                self.assertEqual(self.load(*lines), 0)
        self.assertEqual(w.file_load("/nema/ovoga.jsonl"), 0)
        self.assertEqual(w.file_load(""), 0)
        self.assertEqual(w.file_load(None), 0)

    def test_a_reply_without_a_size_keeps_the_last_one(self):
        empty = json.dumps({"type": "assistant", "message": {"content": [{"type": "text", "text": "a"}], "usage": {}}})
        self.assertEqual(self.load(prompt(), reply(250_000), empty), 83)

    def test_only_what_was_added_is_read_and_the_number_follows_it(self):
        path = self.write(prompt(), reply(100_000))
        w.file_doing(path)
        self.assertEqual(w.file_load(path), 0)
        with open(path, "a") as f:
            f.write(reply(260_000) + "\n")
        w.file_doing(path)
        self.assertEqual(w.file_load(path), 86)
        with open(path, "a") as f:
            f.write(BOUNDARY + "\n")
        w.file_doing(path)
        self.assertEqual(w.file_load(path), 0)

    def test_the_start_of_a_long_file_is_not_read_to_find_the_size_but_the_first_message_is(self):
        old = w.STEPS_AT
        self.addCleanup(setattr, w, "STEPS_AT", old)
        w.STEPS_AT = 2000
        filler = [reply(50_000) for _ in range(60)]
        self.assertEqual(self.load(prompt("Ti si radna. Radi."), *filler, reply(170_000)), 85)

    def test_nothing_of_the_conversation_is_told(self):
        path = self.write(prompt("tajna123 ti si radna"), reply(260_000))
        w.file_doing(path)
        self.assertNotIn("tajna123", json.dumps([w.file_doing(path), w.file_load(path)]))


def environ_of(**env):
    """A process that waits, with exactly this environment; its pid and the process"""
    p = subprocess.Popen([sys.executable, "-I", "-c", "import time; time.sleep(60)"], env=env)
    for _ in range(200):  # just after the start the environment of the process can still read as empty
        with open("/proc/%d/environ" % p.pid, "rb") as f:
            if f.read(1) or not env:
                break
        time.sleep(0.01)
    return p


class T3(unittest.TestCase):
    """A session of Claude Code in T3 Code is an app of its own: its thread is read from the environment of the process."""

    def setUp(self):
        self.home = tempfile.mkdtemp()
        self.addCleanup(subprocess.call, ["rm", "-rf", self.home])
        self.sessions = self.home + "/sessions/"
        os.makedirs(self.sessions)
        for name, value in (("SESSIONS", self.sessions), ("T3_ENVIRONMENT", self.home + "/environment-id")):
            self.addCleanup(setattr, w, name, getattr(w, name, None))
            setattr(w, name, value)
        self.addCleanup(w.last_whole.clear)
        self.addCleanup(w.perms.clear)
        self.addCleanup(w.t3_threads.clear)
        with open(w.T3_ENVIRONMENT, "w") as f:
            f.write(U2 + "\n")

    def session(self, proc, entrypoint="t3-code", status="busy", at=1000, **kw):
        path = self.sessions + "s%d.json" % proc.pid
        with open(path, "w") as f:
            json.dump(dict({"pid": proc.pid, "sessionId": SID, "kind": "interactive", "status": status, "statusUpdatedAt": at, "cwd": "/p",
                            "name": "otok 1.72.0", "entrypoint": entrypoint}, **kw), f)
        return path

    def proc(self, **env):
        p = environ_of(**env)
        self.addCleanup(lambda: (p.kill(), p.wait()))
        return p

    def job(self, path):
        active, needs, idle = w.read_sessions([path], 2000)
        (job,) = active.values()
        return job

    def test_it_is_t3_and_still_claude(self):
        p = self.proc(T3CODE_THREAD_ID=U1, HOME="/tmp")
        job = self.job(self.session(p))
        self.assertEqual((job["app"], job["name"], job["chat"], job["pids"]), ("t3", "Claude", U2 + "/" + U1, []))

    def test_the_other_entrances_are_what_they_were(self):
        p = self.proc(T3CODE_THREAD_ID=U1)
        for entry, app in (("claude-desktop", "claude"), ("cli", "terminal"), ("", "terminal")):
            with self.subTest(entry=entry):
                job = self.job(self.session(p, entry, hostSessionId="local_x"))
                self.assertEqual(job["app"], app)
                self.assertNotIn(U1, json.dumps(job))  # the thread of T3 is read for T3 only
                w.last_whole.clear()

    def test_nothing_but_the_thread_is_kept_of_the_environment(self):
        p = self.proc(T3CODE_THREAD_ID=U1, SECRET_KEY="tajna123", PATH="/usr/bin")
        path = self.session(p)
        self.job(path)
        everything = json.dumps([list(w.t3_threads.values()), self.job(path)])
        self.assertNotIn("tajna123", everything)
        self.assertNotIn("/usr/bin", everything)
        self.assertIn(U1, everything)

    def test_a_thread_that_is_not_an_id_is_refused(self):
        for bad in ("../../etc/passwd", "11111111-2222-3333-4444-55555555555", U1 + "x", U1.upper() + "\n", "t3code://x", "", U1 + "/" + U1, "x" * 5000):
            with self.subTest(bad=bad[:40]):
                p = self.proc(T3CODE_THREAD_ID=bad)
                job = self.job(self.session(p))
                self.assertEqual((job["app"], job["chat"]), ("t3", ""))
                w.last_whole.clear()

    def test_an_environment_that_is_not_an_id_is_refused(self):
        p = self.proc(T3CODE_THREAD_ID=U1)
        for bad in ("../x", "abc", U2 + "/", "", "t3code://x"):
            with self.subTest(bad=bad):
                with open(w.T3_ENVIRONMENT, "w") as f:
                    f.write(bad)
                w.t3_threads.clear()
                w.last_whole.clear()
                self.assertEqual(self.job(self.session(p))["chat"], "")

    def test_without_a_thread_or_an_environment_there_is_only_the_window(self):
        p = self.proc(PATH="/usr/bin")
        self.assertEqual(self.job(self.session(p))["chat"], "")
        p = self.proc(T3CODE_THREAD_ID=U1)
        os.unlink(w.T3_ENVIRONMENT)
        w.t3_threads.clear()
        w.last_whole.clear()
        self.assertEqual(self.job(self.session(p))["chat"], "")

    def test_a_thread_started_over_mcp_is_a_thread_too(self):
        p = self.proc(T3CODE_THREAD_ID="mcp:" + U1)
        self.assertEqual(w.t3_chat(p.pid), U2 + "/mcp:" + U1)

    def test_nothing_else_passes_as_a_thread_or_an_environment(self):
        for bad in ("mcp:", "mcp:abc", "mcp:mcp:" + U1, "x:" + U1, "MCP:" + U1, "mcp%3A" + U1, "mcp:" + U1 + "/x", " " + U1):
            with self.subTest(thread=bad):
                self.assertEqual(w.t3_chat(self.proc(T3CODE_THREAD_ID=bad).pid), "")
        with open(w.T3_ENVIRONMENT, "w") as f:
            f.write("mcp:" + U2)
        self.assertEqual(w.t3_chat(self.proc(T3CODE_THREAD_ID=U1).pid), "", "okruženje je uvijek čist uuid")

    def test_a_process_that_is_gone_has_no_thread_and_is_no_error(self):
        self.assertEqual(w.t3_chat(2 ** 22 + 12345), "")

    def test_the_thread_is_read_once_for_a_process(self):
        p = self.proc(T3CODE_THREAD_ID=U1)
        path = self.session(p)
        self.job(path)
        calls = []
        real = open
        def watching(file, *a, **k):
            calls.append(str(file))
            return real(file, *a, **k)
        w.last_whole.clear()
        from unittest import mock
        with mock.patch("builtins.open", watching):
            self.job(path)
        self.assertEqual([c for c in calls if c.endswith("/environ")], [])

    def test_a_question_and_a_title_of_a_job_done_are_t3_too(self):
        p = self.proc(T3CODE_THREAD_ID=U1)
        path = self.session(p, status="waiting")
        active, needs, idle = w.read_sessions([path], 2000)
        (need,) = needs.values()
        self.assertEqual((need["app"], need["chat"], need["name"]), ("t3", U2 + "/" + U1, "Claude"))
        steps = [{"key": "cc:a", "app": "t3", "name": "Claude", "text": "Prvi korak", "at": 5, "ms": 1000, "said": "", "chat": U2 + "/" + U1},
                 {"key": "cc:a", "app": "t3", "name": "Claude", "text": "Drugi korak", "at": 6, "ms": 1000, "said": "", "chat": U2 + "/" + U1}]
        (job,) = w.done_jobs(steps)
        self.assertEqual((job["text"], job["app"], job["chat"]), ("Drugi korak", "t3", U2 + "/" + U1))

    def test_the_number_of_a_full_conversation_is_in_the_job(self):
        p = self.proc(T3CODE_THREAD_ID=U1)
        tx = self.sessions + "tx.jsonl"
        with open(tx, "w") as f:
            f.write(prompt("Ti si radna. Radi.") + "\n" + reply(180_000) + "\n")
        self.addCleanup(w.doing_state.clear)
        old = w.transcript
        self.addCleanup(setattr, w, "transcript", old)
        w.transcript = lambda d: tx
        self.assertEqual(self.job(self.session(p))["load"], 90)

    def test_the_tools_that_are_installed_say_whether_t3_is(self):
        self.assertIn("t3", w.detect_tools())


class T3Open(unittest.TestCase):
    """open.sh and t3-window.sh with stand-ins for hyprctl, setsid and t3code: what they would have run is written to a file."""

    def setUp(self):
        self.bin = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.bin)
        self.log = self.bin + "/log"
        stubs = {
            "hyprctl": 'if [ "$1" = clients ]; then n=$(cat "$BIN/n" 2>/dev/null || echo 0); echo $((n+1)) > "$BIN/n"; if [ -f "$BIN/late" ] && [ "$n" -lt 3 ]; then echo "[]"; else cat "$BIN/clients"; fi; else echo "hyprctl $*" >> "$LOG"; fi',
            "setsid": 'shift; echo "setsid $*" >> "$LOG"',
            "t3code": 'echo "t3code $*" >> "$LOG"',
            "sleep": "true",
        }
        for name, body in stubs.items():
            with open(self.bin + "/" + name, "w") as f:
                f.write("#!/bin/sh\n" + body + "\n")
            os.chmod(self.bin + "/" + name, 0o755)
        self.windows([{"class": "com.t3tools.T3Code", "address": "0xabc123", "pid": 5}])

    def windows(self, clients):
        with open(self.bin + "/clients", "w") as f:
            json.dump(clients, f)

    def run_open(self, *args):
        env = {"PATH": self.bin + ":/usr/bin:/bin", "BIN": self.bin, "LOG": self.log, "HOME": self.bin}
        r = subprocess.run(["bash", os.path.join(DIR, "open.sh"), *args], env=env, capture_output=True, text=True, timeout=20)
        self.assertEqual((r.returncode, r.stderr), (0, ""))
        if not os.path.exists(self.log):
            return []
        with open(self.log) as f:
            return f.read().splitlines()

    def test_a_click_opens_the_thread_and_raises_the_window(self):
        ran = self.run_open("t3", "", U2 + "/" + U1, "", "")
        self.assertEqual(ran, ["setsid t3code t3code://threads/%s/%s" % (U2, U1), 'hyprctl dispatch hl.dsp.focus({ window = "address:0xabc123" })'])

    def test_a_thread_started_over_mcp_opens_with_its_colon_encoded(self):
        ran = self.run_open("t3", "", U2 + "/mcp:" + U1, "", "")
        self.assertEqual(ran, ["setsid t3code t3code://threads/%s/mcp%%3A%s" % (U2, U1), 'hyprctl dispatch hl.dsp.focus({ window = "address:0xabc123" })'])

    def test_without_a_good_thread_it_is_only_the_window(self):
        for chat in ("", U1, U2 + "/", "../x/" + U1, U2 + "/" + U1 + "/x", U2 + "/" + U1 + " ; touch x", "$(id)/" + U1, U2.upper() + "/" + U1, "mcp:" + U2 + "/" + U1, U2 + "/mcp:", U2 + "/x:" + U1, U2 + "/mcp%3A" + U1, U2 + "/mcp:mcp:" + U1):
            with self.subTest(chat=chat):
                os.path.exists(self.log) and os.unlink(self.log)
                self.assertEqual(self.run_open("t3", "", chat, "", ""), ['hyprctl dispatch hl.dsp.focus({ window = "address:0xabc123" })'])

    def test_a_window_that_is_not_there_is_started(self):
        self.windows([])
        self.assertEqual(self.run_open("t3", "", "", "", ""), ["setsid t3code"])
        os.unlink(self.log)

    def test_a_link_that_was_sent_starts_t3_code_once_and_the_window_is_raised_when_it_comes(self):
        self.windows([])
        link = "setsid t3code t3code://threads/%s/%s" % (U2, U1)
        self.assertEqual(self.run_open("t3", "", U2 + "/" + U1, "", ""), [link], "bez prozora samo poveznica, T3 Code se ne pokreće drugi put")
        os.unlink(self.log)
        self.windows([{"class": "com.t3tools.T3Code", "address": "0xabc123", "pid": 5}])
        os.unlink(self.bin + "/n")
        open(self.bin + "/late", "w").close()  # the window shows after a few looks
        self.assertEqual(self.run_open("t3", "", U2 + "/" + U1, "", ""), [link, 'hyprctl dispatch hl.dsp.focus({ window = "address:0xabc123" })'])

    def test_the_old_ways_are_the_old_ways(self):
        self.assertEqual(self.run_open("claude", "", "local_" + SID, "", ""), ["setsid claude-desktop claude://code/continue?session=local_%s&source=desktop_action" % SID])

class T3Reply(unittest.TestCase):
    """reply.sh to a thread of T3 Code, with a stand-in for `t3` first in PATH: the real one is never run."""

    def setUp(self):
        self.home = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.home)
        self.fake('echo \'{"threadId": "x"}\'')

    def fake(self, body):
        with open(self.home + "/t3", "w") as f:
            f.write('#!/bin/sh\nprintf "%s\\n" "$@" > "$HOME/args"\ncat > "$HOME/stdin"\n' + body + "\n")
        os.chmod(self.home + "/t3", 0o755)

    def reply(self, to, text, path=None):
        env = {"HOME": self.home, "PATH": path or self.home + ":/usr/bin:/bin"}
        return subprocess.run(["bash", os.path.join(DIR, "reply.sh"), to, text], capture_output=True, text=True, env=env, timeout=30).stdout.strip()

    def got(self, name):
        with open(self.home + "/" + name, encoding="utf-8") as f:
            return f.read()

    def test_the_words_go_to_the_thread_through_stdin_as_they_are(self):
        words = "-rf \"navodnici\" 'jedni' $HOME $(id) `x` čćšž\ndrugi red \\n"
        for thread in (U1, "mcp:" + U1):
            with self.subTest(thread=thread):
                self.assertEqual(self.reply("t3:" + thread, words), "ok")
                self.assertEqual(self.got("args").splitlines(), ["thread", "send", "--json", thread, "-"])
                self.assertEqual(self.got("stdin"), words)

    def test_long_words_are_cut_as_for_orca_and_empty_ones_are_not_sent(self):
        words = "x" + "čćšž" * 700
        self.assertEqual(self.reply("t3:" + U1, words), "ok")
        self.assertEqual((len(self.got("stdin")), self.got("stdin")), (2400, words[:2400]))
        os.unlink(self.home + "/args")
        self.assertEqual(self.reply("t3:" + U1, "  \n "), "error: prazna poruka")
        self.assertFalse(os.path.exists(self.home + "/args"))

    def test_what_went_wrong_is_said(self):
        cases = (
            ("exit 124", "T3 Code nije potvrdio, provjeri nit"),  # what `timeout` gives when it stops the command
            ("echo 'No running T3 Code server uses /home/x/.t3' >&2; exit 1", "T3 Code nije upaljen"),
            ("echo 'The thread was not found, or it is archived.' >&2; exit 1", "nit nije pronađena"),
            ("""echo '{"error": "The thread was not found."}'; exit 1""", "nit nije pronađena"),
            ("echo 'boom' >&2; exit 1", "T3 Code nije primio poruku"),
            ("""echo '{"threadId": "x"}'; exit 1""", "T3 Code nije primio poruku"),
            ("echo 'ok'", "T3 Code nije primio poruku"),
            ("echo '{}'", "T3 Code nije primio poruku"),
        )
        for body, said in cases:
            with self.subTest(body=body):
                self.fake(body)
                self.assertEqual(self.reply("t3:" + U1, "Bok"), "error: " + said)

    def test_a_warning_next_to_a_message_that_went_is_not_an_error(self):
        self.fake("""echo 'Warning: update available' >&2; echo '{"threadId": "x"}'""")
        self.assertEqual(self.reply("t3:" + U1, "Bok"), "ok")

    def test_without_the_command_it_is_said(self):
        bare = self.home + "/bare"
        os.mkdir(bare)
        for name in ("bash", "timeout", "jq", "mktemp", "rm", "cat"):
            os.symlink(shutil.which(name), bare + "/" + name)
        self.assertEqual(self.reply("t3:" + U1, "Bok", bare), "error: T3 nije instaliran")

    def test_a_bad_mark_runs_nothing(self):
        for to in ("t3:", "t3:abc", "t3:mcp:", "t3:" + U1 + " ; id", "t3:--help", "t3:" + U2 + "/" + U1, "t3:mcp:mcp:" + U1, "T3:" + U1, "mcp:" + U1):
            with self.subTest(to=to):
                self.assertEqual(self.reply(to, "Bok"), "error: chat nije pronađen")
                self.assertFalse(os.path.exists(self.home + "/args"))


if __name__ == "__main__":
    unittest.main()
