#!/bin/bash
# @raycast.schemaVersion 1
# @raycast.title ILA Dev Desk
# @raycast.mode silent
# @raycast.packageName Dev
# @raycast.icon 🧠
# @raycast.description Open WezTerm + tmux "ila-desk": Foreman (Sonnet) | Coder (Opus) | flex shell — all in ila-app.

set -e

SESSION="ila-desk"
ILA="$HOME/Dev/projects/ila-app"

# Make sure tmux + claude are reachable from Raycast's PATH
export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.npm-global/bin:$PATH"

# Create the 3-pane layout only if the session doesn't already exist.
# If it does exist, we just attach — existing panes are left untouched.
if ! tmux has-session -t "=$SESSION" 2>/dev/null; then
  tmux new-session  -d  -s "$SESSION" -c "$ILA"   # pane 0 → Foreman
  tmux split-window -h  -t "$SESSION" -c "$ILA"   # pane 1 → Coder
  tmux split-window -h  -t "$SESSION" -c "$ILA"   # pane 2 → flex shell (git / vercel / on-demand /design /verify)
  tmux select-layout -t "$SESSION" even-horizontal

  # Let the shells finish loading their profile before sending keystrokes.
  sleep 1

  # Always-on roles. Pane 2 is left as a plain shell on purpose.
  tmux send-keys -t "$SESSION":0.0 'claude --model sonnet "/foreman"' Enter
  tmux send-keys -t "$SESSION":0.1 'claude --model opus "/brain"'     Enter

  tmux select-pane -t "$SESSION":0.0
fi

open -na WezTerm --args start -- tmux attach -t "$SESSION"

# Stretch the new window across the left two screens (reuses the existing Raycast script).
sleep 1.5
"$HOME/Dev/dotfiles/raycast_scripts/window-stretch-2.sh" >/dev/null 2>&1 || true
