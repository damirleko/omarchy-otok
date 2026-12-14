#!/usr/bin/env python3
"""Work that waits in ~/Projekti, for the overview (Na čekanju, Damir, 14.12.2026.).

One line of JSON, then it ends: [{"repo", "dir", "path", "branch", "kind", "count", "since"}].
kind "dirty": changes not committed (count of them); kind "branch": the folder is on a branch with commits
the main branch does not have. Whether a branch has an open pull request is known to the island (news.py),
so it leaves those out. A branch merged by squash is not waiting: every file it changed is in main as it is
there. Claude's own worktrees (.claude/worktrees) are sessions, not folders that wait."""
import json
import os
import re
import subprocess
import sys

ROOT = os.environ.get("OTOK_PROJECTS") or os.path.expanduser("~/Projekti")
MOST = 40  # folders looked at
PATHS = 300  # changed paths whose times are read


def git(cwd, *args):
    try:
        p = subprocess.run(["git", "-C", cwd, *args], capture_output=True, text=True, timeout=10,
                           stdin=subprocess.DEVNULL, env=dict(os.environ, GIT_OPTIONAL_LOCKS="0", GIT_LITERAL_PATHSPECS="1", LC_ALL="C"))
        return p.stdout if p.returncode == 0 else None
    except Exception:
        return None


def repo_name(cwd):
    url = (git(cwd, "remote", "get-url", "origin") or "").strip()
    m = re.search(r"[/:]([^/:]+?)(?:\.git)?/?$", url)
    return m.group(1) if m else ""


def main_ref(cwd):
    head = (git(cwd, "symbolic-ref", "-q", "refs/remotes/origin/HEAD") or "").strip()
    if head:
        return head
    for ref in ("refs/remotes/origin/main", "refs/remotes/origin/master", "refs/heads/main", "refs/heads/master"):
        if git(cwd, "rev-parse", "-q", "--verify", ref) is not None:
            return ref
    return ""


def changed(cwd):
    """(how many changes there are, ms of the newest)"""
    out = git(cwd, "status", "--porcelain=v1", "-z")
    if not out:
        return 0, 0
    parts, paths, i = out.split("\0"), [], 0
    while i < len(parts):
        entry = parts[i]
        if len(entry) > 3:
            paths.append(entry[3:])
            if entry[0] in "RC":
                i += 1  # the old name follows
        i += 1
    newest = 0
    for p in paths[:PATHS]:
        try:
            newest = max(newest, os.lstat(os.path.join(cwd, p)).st_mtime)
        except OSError:
            pass
    return len(paths), int(newest * 1000)


def waiting_branch(cwd, branch):
    """ms of its last commit when the branch waits, else 0"""
    base = main_ref(cwd)
    if not base or branch in ("main", "master") or base.endswith("/" + branch):
        return 0
    ahead = (git(cwd, "rev-list", "--count", base + "..HEAD") or "0").strip()
    if not ahead.isdigit() or int(ahead) == 0:
        return 0
    fork = (git(cwd, "merge-base", base, "HEAD") or "").strip()
    names = git(cwd, "diff", "--name-only", "--no-renames", "-z", fork, "HEAD") if fork else None
    files = [f for f in (names or "").split("\0") if f]
    # Merged by squash: main has every file of it as it is here. A very big branch is not looked at, it waits.
    if 0 < len(files) <= PATHS and git(cwd, "diff", "--quiet", base, "HEAD", "--", *files) is not None:
        return 0
    at = (git(cwd, "log", "-1", "--format=%ct", "HEAD") or "").strip()
    return int(at) * 1000 if at.isdigit() else 0


def look(path):
    out = []
    branch = (git(path, "symbolic-ref", "-q", "--short", "HEAD") or "").strip()
    repo, folder = repo_name(path), os.path.basename(path)
    count, since = changed(path)
    if count:
        out.append({"repo": repo, "dir": folder, "path": path, "branch": branch, "kind": "dirty", "count": count, "since": since})
    if branch:
        at = waiting_branch(path, branch)
        if at:
            out.append({"repo": repo, "dir": folder, "path": path, "branch": branch, "kind": "branch", "count": 0, "since": at})
    return out


def scan(root=ROOT):
    try:
        names = sorted(os.listdir(root))
    except OSError:
        return []
    out = []
    for name in names[:MOST]:
        path = os.path.join(root, name)
        if not name.startswith(".") and os.path.isdir(path) and os.path.exists(os.path.join(path, ".git")):
            out.extend(look(path))
    return sorted(out, key=lambda r: -r["since"])


if __name__ == "__main__":
    print(json.dumps(scan()), flush=True)
    sys.exit(0)
