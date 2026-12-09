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
#   .github/scripts/screenshot-or-pending.sh --report
#       before the window tests: records whether this runner has a desktop session
#       (CUI_DESKTOP=1 or 0 in $GITHUB_ENV, and a job-summary line), so the evidence
#       is reported even when a required window test fails and later steps are skipped
#   .github/scripts/screenshot-or-pending.sh --summary TESTS_OUTCOME SCREENSHOT_OUTCOME
#       always-run: one job-summary table of the window tests and the screenshots,
#       telling PENDING (no desktop) from a failed or skipped screenshot; it never
#       changes the job's result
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
os=${RUNNER_OS:-$(uname -s)}
summary=${GITHUB_STEP_SUMMARY:-/dev/null}

case ${1-} in
  --report)
    echo "CUI_DESKTOP=$desktop" >> "${GITHUB_ENV:-/dev/null}"
    if ((desktop)); then
      echo "- $os: desktop session present; native screenshots will be taken after the window tests" >> "$summary"
    else
      echo "- $os: no desktop session; native screenshots will be PENDING (unverified, not passed)" >> "$summary"
    fi
    echo "desktop session: $desktop"
    exit 0
    ;;
  --summary)
    tests=${2:-unknown} shot=${3:-unknown}
    if [ "$tests" != success ]; then
      shots="not reached: the window tests did not pass ($tests)"
    elif ((!desktop)); then
      shots="PENDING: no desktop session (unverified, not passed)"
    else
      shots=$shot
    fi
    {
      echo "| $os evidence | result |"
      echo "| --- | --- |"
      echo "| window tests (CUI_REQUIRE_APP=${CUI_REQUIRE_APP:-}) | $tests |"
      echo "| native screenshots | $shots |"
    } >> "$summary"
    exit 0
    ;;
esac

if ((desktop)); then
  exec make "$@" screenshot
fi
msg="native screenshots PENDING on $os: the runner has no desktop session, so they are unverified here, not passed"
echo "::warning::$msg"
echo "- $msg" >> "$summary"
