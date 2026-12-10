-- Size baselines for `scripts/build_cui.lua size-report` (bytes), per build profile and
-- per platform ("browser" for --target browser), written by `size-report --record` from
-- a clean build and committed. Sizes are never compared across profiles or platforms.
-- Every example program (each entry: orbital-hud-hud too) needs a baseline and fails the
-- report more than 10% over it; a --static program is checked when it has one. The
-- provider's files are reported against theirs, and the production browser cui.a must
-- stay within the release's gzip -9 budget (0.3.0: 12,012,233 bytes, BROWSER_GZIP_BUDGET in
-- scripts/build_cui.lua) and under 12 MiB gzip -9 (CI checks the validation profile it
-- builds against its own baselines).
return {
   production = {
      browser = {
         examples = {
            ["async-dashboard"] = 21922028,
            ["caffeine-instrument"] = 17561870,
            ["hello-cui"] = 17054324,
            ["orbital-hud"] = 17213286,
            ["orbital-hud-hud"] = 15974174,
            ["todo-cui"] = 19554152,
            ["workbench-studio"] = 22217270,
         },
         files = {
            ["cui.a"] = 39726886,
            ["cui.a gzip -9"] = 10615748,
         },
      },
      linux = {
         examples = {
            ["async-dashboard"] = 2422728,
            ["caffeine-instrument"] = 1491200,
            ["hello-cui"] = 1050528,
            ["hello-cui --static"] = 65240120,
            ["orbital-hud"] = 1668872,
            ["todo-cui"] = 2198216,
            ["workbench-studio"] = 2526704,
         },
         files = {
            ["cui.a"] = 83264464,
            ["cui.so"] = 37140416,
         },
      },
   },
   validation = {
      browser = {
         examples = {
            ["async-dashboard"] = 21399887,
            ["caffeine-instrument"] = 17276876,
            ["hello-cui"] = 16825450,
            ["orbital-hud"] = 16962132,
            ["orbital-hud-hud"] = 15767065,
            ["todo-cui"] = 19112249,
            ["workbench-studio"] = 21741368,
         },
         files = {
            ["cui.a"] = 34492192,
            ["cui.a gzip -9"] = 8975087,
         },
      },
   },
}
