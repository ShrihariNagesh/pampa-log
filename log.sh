#!/bin/bash
# Stop hook (user settings, so it runs for every session): adds today's date to
# days.txt and pushes it, once per day, when today was a PAMPA day: a file in the
# handoff folder changed today, or (backup) the hook's cwd is inside PAMPA.
# Silent and always exits 0; the git work runs in the background.

pampa=/Users/shriharinagesh/Developer/PAMPA
handoff=$pampa/Docs/Handoff

cd "$(dirname "$0")" 2>/dev/null || exit 0
today=$(date +%F)
grep -qxF "$today" days.txt 2>/dev/null && exit 0

# Handoff file changed since local midnight? Stops at the first hit; .DS_Store etc. don't count.
if [ -z "$(find "$handoff" -type f ! -name '.*' -newermt "$today" -print -quit 2>/dev/null)" ]; then
  [ -t 0 ] && exit 0                                   # run by hand, no hook input
  cwd=$(/usr/bin/plutil -extract cwd raw -o - - 2>/dev/null) && [ -n "$cwd" ] || exit 0
  real=$(cd "$cwd" 2>/dev/null && /bin/pwd -P) && cwd=$real   # symlinks + on-disk letter case
  case "$cwd/" in "$pampa/"*) ;; *) exit 0 ;; esac     # PAMPA or below, not PAMPA_pf1 etc.
fi

(
  lock=.git/log.lock
  find "$lock" -maxdepth 0 -mmin +10 -exec rmdir {} \;   # left behind by a killed run
  mkdir "$lock" || exit                                  # another run is already logging
  trap 'rmdir "$lock"' EXIT
  export GIT_TERMINAL_PROMPT=0

  git pull --rebase --autostash --quiet || exit          # offline: retry at the next Stop
  grep -qxF "$today" days.txt && exit                    # logged from another machine
  [ -n "$(tail -c1 days.txt)" ] && echo >> days.txt
  echo "$today" >> days.txt
  git commit --quiet -m "log $today" days.txt || exit
  git push --quiet || git reset --quiet --keep HEAD~1    # undo, so the next Stop retries
) </dev/null >/dev/null 2>&1 &

exit 0
