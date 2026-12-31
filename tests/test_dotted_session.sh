#!/usr/bin/env bash
# Run with a private server so the user's sessions and save files are untouched.
set -eu

plugin="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
scratch="$(mktemp -d)"
socket="$scratch/tmux"
trap 'tmux -S "$socket" kill-server 2>/dev/null || true; rm -rf "$scratch"' EXIT

export HOME="$scratch" SHELL=/bin/sh
unset TMUX
tmux -S "$socket" -f /dev/null new-session -d -s control
tmux -S "$socket" set-option -g @resurrect-dir "$scratch"
tmux -S "$socket" set-option -g @resurrect-processes false
tmux -S "$socket" set-option -g base-index 1
# Older tmux versions replace dots in session names with underscores.
tmux -S "$socket" new-session -d -s v3.69-x
if ! tmux -S "$socket" list-sessions -F '#{session_name}' | grep -Fxq v3.69-x; then
	exit 0
fi
tmux -S "$socket" kill-session -t 'v3.69-x:'
tmux -S "$socket" new-window -d -t control
printf 'pane\tv3.69-x\t%s\t0\t:\t0\t:title\t:/tmp\t0\tsh\t:\n' 1 2 > "$scratch/last"

TMUX="$socket,$(tmux -S "$socket" display-message -p '#{pid}'),0" bash "$plugin/scripts/restore.sh" 2>"$scratch/restore.log"
windows="$(tmux -S "$socket" list-windows -t 'v3.69-x:' -F '#{window_index}')"
if [ "$windows" != $'1\n2' ]; then
	cat "$scratch/restore.log" >&2
	echo "Expected windows 1 and 2, got: $windows" >&2
	exit 1
fi
