"""1.112.0: the "done" event tells in "made" whether a pull request was opened in that job, not earlier in the conversation."""
import datetime, json, os, tempfile, unittest
from otok import load

w = load("watch")
START = 1_700_000_000_000  # ms: when the job that ends began, long ago
URL = "https://github.com/example/repo/pull/7"


def stamp(ms):
    return datetime.datetime.fromtimestamp(ms / 1000, datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000Z")


def said(at, text="Napravi"):
    return {"type": "user", "timestamp": stamp(at), "message": {"content": text}}


def pr(at, ident, error=False):
    """The call that makes a pull request and its answer"""
    return [{"type": "assistant", "timestamp": stamp(at), "message": {"content": [
                {"type": "tool_use", "id": ident, "name": "Bash", "input": {"command": "gh pr create --draft"}}]}},
            {"type": "user", "timestamp": stamp(at + 1000), "message": {"content": [
                {"type": "tool_result", "tool_use_id": ident, "is_error": error, "content": URL}]}}]


class ClaudeDone(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.path = os.path.join(self.dir.name, "tx.jsonl")
        w.doing_state.clear()

    def add(self, *lines):
        with open(self.path, "a") as f:
            f.write("".join(json.dumps(d) + "\n" for d in lines))

    def done(self, since):
        """The job of the "done" event of a turn that began at `since`, as the main loop makes it"""
        job = {"key": "cc:1", "tx": self.path, "since": since, "said": "", "made": w.file_doing(self.path)[2]}
        return w.finished_job(job)

    def test_a_pull_request_of_the_job_is_told(self):
        self.add(said(START), *pr(START + 5000, "a"))
        self.assertGreater(self.done(START)["made"], 0)

    def test_the_one_of_an_earlier_job_is_not(self):
        self.add(said(START - 600_000), *pr(START - 500_000, "a"), said(START), )
        job = self.done(START)
        self.assertEqual(job["made"], 0)
        self.assertEqual(w.file_doing(self.path)[2], 0, "too old to be news on the first reading")

    def test_the_count_of_the_session_stays_for_github(self):
        now = int(datetime.datetime.now().timestamp() * 1000)
        self.add(said(now - 60_000), *pr(now - 50_000, "a"), said(now - 1000, "Dalje"))
        self.assertEqual(self.done(now - 1000)["made"], 0, "not of this job")
        self.assertEqual(w.file_doing(self.path)[2], 1, "the rows of a session in a turn keep the count")

    def test_two_jobs_one_after_the_other(self):
        self.add(said(START), *pr(START + 5000, "a"))
        self.assertGreater(self.done(START)["made"], 0)
        self.add(said(START + 100_000), *pr(START + 105_000, "b"))
        self.assertGreater(self.done(START + 100_000)["made"], 0)
        self.add(said(START + 200_000))
        self.assertEqual(self.done(START + 200_000)["made"], 0)

    def test_a_long_job_read_for_the_first_time_after_the_pull_request(self):
        self.add(said(START), *pr(START + 5000, "a"))  # START is far from now: too old to be counted as news
        self.assertGreater(self.done(START)["made"], 0)

    def test_a_call_that_failed_is_none(self):
        self.add(said(START), *pr(START + 5000, "a", error=True))
        self.assertEqual(self.done(START)["made"], 0)

    def test_a_message_in_the_middle_of_the_job_does_not_take_it_back(self):
        self.add(said(START), *pr(START + 5000, "a"), said(START + 8000, "I ovo"))
        self.assertGreater(self.done(START)["made"], 0)


TID = "T-11111111-2222-3333-4444-555555555555"


def wrote(text="Napravi"):
    return {"role": "user", "content": [{"type": "text", "text": text}]}


def shell(ident, command="gh pr create --draft", code=0, output=URL, status="done"):
    run = {"status": status, "result": {"exitCode": code, "output": output}}
    return [{"role": "assistant", "content": [{"type": "tool_use", "id": ident, "name": "shell_command", "input": {"command": command}}]},
            {"role": "user", "content": [{"type": "tool_result", "toolUseID": ident, "run": run}]}]


def thread(state, *msgs):
    return {"meta": {"lastKnownAgentState": {"state": state}}, "messages": [m for x in msgs for m in (x if isinstance(x, list) else [x])]}


class AmpDone(unittest.TestCase):
    def made(self, *msgs):
        return w.amp_thread(thread("idle", *msgs), START)["made"]

    def test_a_pull_request_after_the_last_message(self):
        self.assertEqual(self.made(wrote(), shell("a")), 1)

    def test_not_one_of_an_earlier_job(self):
        self.assertEqual(self.made(wrote(), shell("a"), wrote("Dalje")), 0)

    def test_only_a_call_that_made_one(self):
        self.assertEqual(self.made(wrote(), shell("a", code=1)), 0)
        self.assertEqual(self.made(wrote(), shell("a", status="error")), 0)
        self.assertEqual(self.made(wrote(), shell("a", output="")), 0, "no address of a pull request")
        self.assertEqual(self.made(wrote(), shell("a", command="gh pr view 7")), 0)
        self.assertEqual(self.made(wrote(), shell("a")[:1]), 0, "still running")

    def test_the_done_event_carries_it(self):
        tracker, info, events = w.Tracker([]), {}, []
        for ex in (thread("idle", wrote()), thread("running_tools", wrote()), thread("idle", wrote(), shell("a")),
                   thread("idle", wrote(), shell("a"))):
            info[TID] = w.amp_settle(info.get(TID), w.amp_thread(ex, START))
            active, needs, idle = w.read_amp([{"id": TID, "title": "Nit"}], info, START)
            events += tracker.update(active, needs, {}, START, idle)[1]
        self.assertEqual([(e["k"], e["job"].get("made")) for e in events], [("start", 0), ("done", 1)])


if __name__ == "__main__":
    unittest.main()
