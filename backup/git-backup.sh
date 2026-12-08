#!/bin/bash
# Nightly GitHub backup of local work. It never changes a folder, a branch, a working file or Git's own index.
#
# For every repository listed in repos.txt it pushes to that repository's own GitHub remote, under refs/backup/<this Mac>/…:
#   heads/<branch>         every local branch, as it stands on this Mac (forced, so it always matches)
#   worktrees/<folder>     a snapshot commit of each working copy's unsaved changes, tracked and untracked
#                          (on top of that copy's current commit; files Git ignores are left out)
# refs/backup/* are not branches: they don't show in GitHub's branch list and Vercel never builds from them.
# Pushes skip repositories' own pre-push checks (--no-verify): those gate real branch pushes, and a backup is never one.
#
# Left out of snapshots, and named in the log: secret-looking files (.env*, keys, *.private, .local/), files over 50 MB,
# and any file whose content looks like a key or token.
#
#   backup/git-backup.sh            run now (the LaunchAgent runs it nightly)
#   backup/git-backup.sh --dry-run  say what would be pushed, push nothing
# Log: ~/Library/Logs/git-backup/<date>.log; summary: ~/Library/Logs/git-backup/last.txt
# Then it runs not-uploaded.py: what has gone more than 7 days without a real upload (report not-uploaded.txt; Monday notification).
set -u
export PATH=/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin
HERE=$(cd "$(dirname "$0")" && pwd)
DRY=0; [ "${1:-}" = "--dry-run" ] && DRY=1
LOGDIR=$HOME/Library/Logs/git-backup; mkdir -p "$LOGDIR"
LOG=$LOGDIR/$(date +%Y-%m-%d).log
MAC=$(scutil --get LocalHostName 2>/dev/null || hostname -s)
NS=refs/backup/$MAC
MAX_BYTES=50000000
EXCLUDE_RX='(^|/)(\.env[^/]*|[^/]*\.(pem|key|p12|pfx|private)|id_(rsa|ed25519|ecdsa)[^/]*|\.local/.*|\.netrc|\.npmrc|\.pypirc)$'
SECRET_RX='eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{10,}|sb_secret_[A-Za-z0-9_-]{20}|sbp_[A-Za-z0-9]{30}|sk-ant-[A-Za-z0-9_-]{20}|sk-[A-Za-z0-9]{40,}|sk-proj-[A-Za-z0-9_-]{80,}|gh[pousr]_[A-Za-z0-9]{30}|github_pat_[A-Za-z0-9_]{30}|AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY-----|re_[A-Za-z0-9]{8}_[A-Za-z0-9]{15}|xox[abpr]-[A-Za-z0-9-]{20}|vercel_[A-Za-z0-9]{20}|pat[A-Za-z0-9]{14}\.[a-f0-9]{60}'
FAILS=0; SUMMARY=""

log() { echo "$(date '+%H:%M:%S') $*" >> "$LOG"; }
note() { SUMMARY="$SUMMARY$*"$'\n'; log "$*"; }

# One working copy: build a snapshot commit in a throwaway index and push it. Returns quietly when there's nothing unsaved.
snapshot() {
  local wt=$1 remote_repo=$2 label head tmp tree commit skipped=0 f size
  label=$(echo "$wt" | sed -e "s|^$HOME/||" -e 's|[^A-Za-z0-9._-]|-|g' -e 's|\.\.*|.|g' -e 's|^\.||' -e 's|\.lock$|-lock|')   # a valid ref name
  head=$(git -C "$wt" rev-parse -q --verify HEAD 2>/dev/null) || { log "  $label: no commit yet, skipped"; return; }
  local gitdir; gitdir=$(git -C "$wt" rev-parse --git-dir)
  case "$gitdir" in /*) ;; *) gitdir="$wt/$gitdir";; esac
  if [ -e "$gitdir/MERGE_HEAD" ] || [ -d "$gitdir/rebase-merge" ] || [ -d "$gitdir/rebase-apply" ]; then log "  $label: merge or rebase in progress, skipped"; return; fi
  [ -z "$(git -C "$wt" status --porcelain 2>/dev/null | head -1)" ] && { log "  $label: nothing unsaved"; return; }
  tmp=$(mktemp -t git-backup-index)
  (
    cd "$wt" || exit 1
    export GIT_INDEX_FILE=$tmp
    git read-tree "$head" && git add -A . 2>>"$LOG" || exit 1
    # leave out anything secret-looking or too big; a tracked file goes back to its committed version
    git -c core.quotepath=off diff --cached --name-only --diff-filter=AM "$head" | while IFS= read -r f; do
      size=$(stat -f %z "$f" 2>/dev/null || echo 0)
      if echo "$f" | grep -qE "$EXCLUDE_RX"; then why="secret-looking name"
      elif [ "$size" -gt "$MAX_BYTES" ]; then why="over 50 MB"
      elif [ -f "$f" ] && LC_ALL=C grep -qaE "$SECRET_RX" "$f" 2>/dev/null; then why="content looks like a key"
      else continue; fi
      git reset -q "$head" -- "$f" 2>/dev/null || git rm -q --cached -- "$f"
      echo "    left out ($why): $f" >> "$LOG"
    done
  ) || { rm -f "$tmp"; note "FAIL $label: could not build the snapshot"; FAILS=$((FAILS+1)); return; }
  tree=$(GIT_INDEX_FILE=$tmp git -C "$wt" write-tree); rm -f "$tmp"
  [ "$tree" = "$(git -C "$wt" rev-parse "$head^{tree}")" ] && { log "  $label: only left-out files changed"; return; }
  commit=$(echo "Backup snapshot of unsaved work in $(echo "$wt" | sed "s|^$HOME|~|"), $(date '+%Y-%m-%d %H:%M'), on top of ${head:0:12}" | git -C "$wt" commit-tree "$tree" -p "$head")
  if [ $DRY = 1 ]; then note "  $label: would push snapshot ${commit:0:12}"; return; fi
  if git -C "$wt" push -q --no-verify --force origin "$commit:$NS/worktrees/$label" >>"$LOG" 2>&1; then note "  $label: snapshot pushed (${commit:0:12})"
  else note "FAIL $label: snapshot push failed"; FAILS=$((FAILS+1)); fi
}

log "=== backup start ($MAC)$([ $DRY = 1 ] && echo ' dry run')"
while IFS= read -r line; do
  repo=$(echo "$line" | sed -e 's/#.*//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'); [ -z "$repo" ] && continue
  repo=$(echo "$repo" | sed "s|^~|$HOME|")
  name=$(basename "$repo")
  [ -d "$repo/.git" ] || { note "FAIL $name: not a Git repository at $repo"; FAILS=$((FAILS+1)); continue; }
  git -C "$repo" remote get-url origin >/dev/null 2>&1 || { note "FAIL $name: no GitHub remote"; FAILS=$((FAILS+1)); continue; }
  log "--- $name"
  # 1. every local branch
  n=$(git -C "$repo" for-each-ref --format=x refs/heads | wc -l | tr -d ' ')
  if [ $DRY = 1 ]; then note "$name: would push $n branches to $NS/heads/"
  elif git -C "$repo" push -q --no-verify --force origin "refs/heads/*:$NS/heads/*" >>"$LOG" 2>&1; then note "$name: $n branches backed up"
  else note "FAIL $name: branch push failed"; FAILS=$((FAILS+1)); fi
  # 2. unsaved work in each working copy, including side copies elsewhere on this Mac
  git -C "$repo" worktree list --porcelain | sed -n 's/^worktree //p' | while IFS= read -r wt; do
    [ -d "$wt" ] && snapshot "$wt" "$repo"
  done
done < "$HERE/repos.txt"
# the snapshot loop runs in a subshell, so read its results back from the log
SNAP_FAILS=$(sed -n '/=== backup start/h; /=== backup start/!H; ${g;p;}' "$LOG" | grep -c '^[0-9:]* FAIL')
[ "$SNAP_FAILS" -gt "$FAILS" ] && FAILS=$SNAP_FAILS
# the weekly nudge: what has sat on this Mac for over 7 days without a real upload (a Mac notification on Mondays)
NOTIFY=""; [ "$(date +%u)" = 1 ] && [ $DRY = 0 ] && NOTIFY=--notify
/usr/bin/python3 "$HERE/not-uploaded.py" $NOTIFY >> "$LOG" 2>&1 || log "not-uploaded report failed"
log "=== backup end: $([ $FAILS = 0 ] && echo ok || echo "$FAILS failure(s)")"
sed -n '/=== backup start/h; /=== backup start/!H; ${g;p;}' "$LOG" > "$LOGDIR/last.txt"
if [ $FAILS -gt 0 ] && [ $DRY = 0 ]; then
  osascript -e "display notification \"$FAILS problem(s). See ~/Library/Logs/git-backup/last.txt\" with title \"Git backup\"" 2>/dev/null
  exit 1
fi
exit 0
