#!/usr/bin/env bash
# CI: `make [ARGS...] screenshot` where windows can open, else an explicit PENDING
# record, never a pass. Linux always can (build_cui.lua runs the examples under Xvfb,
# cage or the headless backend). A macOS runner can when its jobs run in a logged-in
# Aqua session; a Windows runner when they run in an interactive session (not
# session 0, the services' session). Otherwise the step leaves a ::warning::
# annotation and a PENDING line in the job summary, and exits 0: the native
# screenshot is then unverified on that OS, and every evidence table says so.
#
#   .github/scripts/screenshot-or-pending.sh [MAKE_ARGS...]
set -euo pipefail

desktop=1
case $(uname -s) in
  Darwin)
    [ "$(launchctl managername 2> /dev/null || true)" = Aqua ] || desktop=0
    ;;
  MINGW* | MSYS*)
    session=$(powershell.exe -NoProfile -Command '(Get-Process -Id $PID).SessionId' 2> /dev/null | tr -d '\r' || true)
    case $session in '' | 0) desktop=0 ;; esac
    ;;
esac

if ((desktop)); then
  exec make "$@" screenshot
fi
msg="native screenshots PENDING on ${RUNNER_OS:-$(uname -s)}: the runner has no desktop session, so they are unverified here, not passed"
echo "::warning::$msg"
echo "- $msg" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
