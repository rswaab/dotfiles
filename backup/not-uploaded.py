#!/usr/bin/env python3
"""What has sat on this Mac for more than 7 days without being properly uploaded to GitHub.

Read-only. It looks at every Git repository directly under ~/Dev/projects, plus those in repos.txt, and at every
side copy (worktree) of each, wherever it lives. A backup under refs/backup/ doesn't count as uploaded: only real
GitHub branches do. It lists three things:
  - repositories with no GitHub remote at all;
  - branches whose oldest commit not on any GitHub branch is more than 7 days old;
  - working copies whose oldest unsaved change (edited or new file, not ignored) is more than 7 days old.

  backup/not-uploaded.py            write the report and print the summary
  backup/not-uploaded.py --notify   also show a Mac notification (the nightly run passes this on Mondays)
Report: ~/Library/Logs/git-backup/not-uploaded.txt
"""
import os, subprocess, sys, time

DAYS = 7
HOME = os.path.expanduser("~")
HERE = os.path.dirname(os.path.abspath(__file__))
REPORT = os.path.join(HOME, "Library/Logs/git-backup/not-uploaded.txt")
now = time.time()
cutoff = now - DAYS * 86400


def git(cwd, *args):
    r = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True)
    return r.stdout if r.returncode == 0 else ""


def short(path):
    return path.replace(HOME, "~", 1)


def days(t):
    return int((now - t) // 86400)


def repos():
    found = []
    base = os.path.join(HOME, "Dev/projects")
    for name in sorted(os.listdir(base)):
        p = os.path.join(base, name)
        if os.path.isdir(os.path.join(p, ".git")):
            found.append(p)
    with open(os.path.join(HERE, "repos.txt")) as f:
        for line in f:
            line = line.split("#")[0].strip()
            if line:
                p = os.path.expanduser(line)
                if p not in found and os.path.isdir(os.path.join(p, ".git")):
                    found.append(p)
    return found


def oldest_unsaved(wt):
    """Oldest modification time among the changed and new files in a working copy (deleted files don't count)."""
    out = subprocess.run(["git", "status", "--porcelain", "-z", "-uall"], cwd=wt, capture_output=True).stdout
    oldest, count = None, 0
    entries = out.split(b"\0")
    i = 0
    while i < len(entries):
        e = entries[i]
        i += 1
        if len(e) < 4:
            continue
        status, path = e[:2], e[3:].decode("utf-8", "replace")
        if status[:1] in (b"R", b"C"):
            i += 1  # the rename's source path follows
        count += 1
        try:
            m = os.lstat(os.path.join(wt, path)).st_mtime
        except OSError:
            continue
        oldest = m if oldest is None else min(oldest, m)
    return count, oldest


def main():
    lines, summary, total = [], [], 0
    for repo in repos():
        name = os.path.basename(repo)
        items = []
        has_remote = bool(git(repo, "remote").strip())
        if has_remote:
            subprocess.run(["git", "fetch", "-q", "origin"], cwd=repo, capture_output=True, timeout=180)  # so "on GitHub" is current
        if not has_remote:
            n = git(repo, "rev-list", "--all", "--count").strip() or "0"
            items.append(f"  no GitHub remote: everything here is only on this Mac ({n} commits)")
        else:
            stale = []
            for b in git(repo, "for-each-ref", "--format=%(refname:short)", "refs/heads").split():
                dates = git(repo, "log", "--format=%ct", b, "--not", "--remotes=origin").split()
                if dates and int(dates[-1]) < cutoff:
                    stale.append((int(dates[-1]), b, len(dates)))
            stale.sort()
            for t, b, n in stale:
                items.append(f"  branch {b}: {n} commit{'' if n == 1 else 's'} not on GitHub, oldest {days(t)} days ago")
        wts = [l[9:] for l in git(repo, "worktree", "list", "--porcelain").splitlines() if l.startswith("worktree ")]
        for wt in wts:
            if not os.path.isdir(wt):
                continue
            count, oldest = oldest_unsaved(wt)
            if count and oldest and oldest < cutoff:
                items.append(f"  unsaved: {count} changed or new file{'' if count == 1 else 's'} in {short(wt)}, oldest {days(oldest)} days ago")
        if items:
            total += len(items)
            lines.append(f"{name} ({short(repo)})")
            lines.extend(items)
            lines.append("")
            branches = sum(1 for i in items if i.startswith("  branch"))
            unsaved = sum(1 for i in items if i.startswith("  unsaved"))
            plural = lambda n, one, many: f"{n} {one if n == 1 else many}"
            parts = (["no GitHub remote"] if not has_remote else []) + ([plural(branches, "branch", "branches") + " not uploaded"] if branches else []) + ([plural(unsaved, "working copy", "working copies") + " with unsaved work"] if unsaved else [])
            summary.append(f"  {name}: " + ", ".join(parts))
    head = [f"Not properly uploaded to GitHub for more than {DAYS} days, as of {time.strftime('%a %d %b %Y %H:%M')}.",
            "Backups under refs/backup/ don't count: only real GitHub branches do.", ""]
    body = head + (["Summary:"] + summary + [""] + lines if total else ["Nothing. Everything older than a week is on GitHub."])
    os.makedirs(os.path.dirname(REPORT), exist_ok=True)
    with open(REPORT, "w") as f:
        f.write("\n".join(body) + "\n")
    print(f"not uploaded for over {DAYS} days: {total} item(s) in {len(summary)} project(s); report {short(REPORT)}")
    for s in summary:
        print(s)
    if "--notify" in sys.argv and total:
        msg = f"{total} item(s) in {len(summary)} project(s) not on GitHub for over a week. See ~/Library/Logs/git-backup/not-uploaded.txt"
        subprocess.run(["osascript", "-e", f'display notification "{msg}" with title "Not uploaded"'], capture_output=True)


main()
