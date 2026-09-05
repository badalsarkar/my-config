#!/bin/sh
# Fuzzy-find a window across every session and switch to it (prefix+w).
#
# Ordering is most-recently-used first, taken from the TMUX_WIN_MRU global
# environment variable that last-pane-track.sh keeps up to date on every
# window focus. Two adjustments to a plain MRU order:
#
#   - windows never focused since the server started (a fresh start, or a
#     tmux-continuum restore) are not in the list at all, so they fall in
#     behind the tracked ones, ordered by tmux's own activity timestamp;
#   - the window we are in right now is demoted to the very bottom, so the
#     first entry is the window to jump back to rather than the one we are
#     already looking at.
#
# Fields are tab-separated the whole way through, because a session name is
# allowed to contain spaces and splitting on whitespace would truncate the
# target we hand back to switch-client.

fmt=$(printf '#{window_id}\t#{window_activity}\t#{session_name}:#{window_index}\t#{window_name}')
mru=$(tmux show-environment -g TMUX_WIN_MRU 2>/dev/null | cut -d= -f2-)

target=$(tmux list-windows -a -F "$fmt" |
  awk -F '\t' -v mru="$mru" '
    BEGIN {
      n = split(mru, ids, " ")
      for (i = 1; i <= n; i++) rank[ids[i]] = i
      current = ids[1]
    }
    {
      id = $1; activity = $2
      # group 0: visited, in MRU order. group 1: never visited, newest
      # activity first. group 2: the window we are in now.
      if (id == current)   printf "2 %010d\t%s\t%s\n", 0, $3, $4
      else if (id in rank) printf "0 %010d\t%s\t%s\n", rank[id], $3, $4
      else                 printf "1 %010d\t%s\t%s\n", 9999999999 - activity, $3, $4
    }' |
  sort | cut -f2- |
  fzf --reverse | cut -f1)

[ -n "$target" ] || exit 0
tmux switch-client -t "$target"
