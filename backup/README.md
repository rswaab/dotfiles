# Nightly Git backup

Every night at 22:30, `git-backup.sh` copies work on this Mac to GitHub for each repository in `repos.txt`. It never changes a folder, a branch, a working file or Git's own index.

## What it uploads

Each repository's backup goes to its own GitHub repository, under `refs/backup/<this Mac's name>/`:

- **`heads/<branch>`:** every local branch, as it stands on this Mac.
- **`worktrees/<folder>`:** a snapshot of each working copy's unsaved changes (edited and new files), on top of that copy's current commit. It covers side copies anywhere on the Mac (`~/.codex/worktrees`, `ila-wt`, …), found through `git worktree list`.

These aren't branches. They don't appear in GitHub's branch list, Vercel never builds from them, and a repository's own pre-push checks are skipped for them.

## The weekly nudge

After each backup, `not-uploaded.py` lists what has gone more than 7 days without a **real** upload. A backup doesn't count.
- **Where:** the list is in `~/Library/Logs/git-backup/not-uploaded.txt`. On Mondays a Mac notification gives the count.
- **What it checks:** every Git repository directly under `~/Dev/projects`, plus `repos.txt`. It lists:
  - repositories with no GitHub remote;
  - branches whose oldest commit not on GitHub is over a week old;
  - working copies whose oldest unsaved change is over a week old.

The goal is an empty list. Run `~/Dev/dotfiles/backup/not-uploaded.py` any time to see it now.

## Never uploaded

- **Files Git ignores.**
- **Secret-looking files:** `.env*`, keys, `*.private` and anything under `.local/`.
- **Files over 50 MB.**
- **Any file whose content looks like a key or token.**

Each file left out is named in the log.

## Use it

```
~/Dev/dotfiles/backup/git-backup.sh             # back up now
~/Dev/dotfiles/backup/git-backup.sh --dry-run   # say what it would push
cat ~/Library/Logs/git-backup/last.txt          # the last run
```

If a run has a problem, a macOS notification says so.

**To get work back:** run `git fetch origin 'refs/backup/*:refs/backup/*'` in a fresh clone. Then check out `refs/backup/<Mac>/heads/<branch>`, or the snapshot under `refs/backup/<Mac>/worktrees/<folder>`.

## Install on a Mac

```
cp ~/Dev/dotfiles/backup/com.swaabi.git-backup.plist ~/Library/LaunchAgents/
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.swaabi.git-backup.plist
```

To stop it: `launchctl bootout gui/$(id -u)/com.swaabi.git-backup`.

**Adding a repository:** add its folder to `repos.txt`. It needs a GitHub remote called `origin`.
