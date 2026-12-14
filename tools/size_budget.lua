-- Size baselines for `scripts/build_cui.lua size-report` (bytes), per build profile and
-- per platform ("browser" for --target browser), written by `size-report --record` from
-- a clean build and committed. Sizes are never compared across profiles or platforms.
-- Every example program (each entry: orbital-hud-hud too) needs a baseline and fails the
-- report more than 10% over it; a --static program is checked when it has one. The
-- provider's files are reported against theirs, and the production browser cui.a must
-- stay within the release's gzip -9 budget (0.4.0: 12,250,000 bytes, BROWSER_GZIP_BUDGET in
-- scripts/build_cui.lua) and under 12 MiB gzip -9 (CI checks the validation profile it
-- builds against its own baselines).
return {
   production = {
      browser = {
         examples = {
            ["async-dashboard"] = 23440360,
            ["caffeine-instrument"] = 18030847,
            ["hello-cui"] = 17389870,
            ["orbital-hud"] = 17565306,
            ["orbital-hud-hud"] = 16154092,
            ["todo-cui"] = 20156408,
            ["workbench-studio"] = 23785097,
         },
         files = {
            ["cui.a"] = 45484626,
            ["cui.a gzip -9"] = 12234434,
         },
      },
      linux = {
         examples = {
            ["async-dashboard"] = 2459232,
            ["async-dashboard --static"] = 84803272,
            ["caffeine-instrument"] = 1543712,
            ["caffeine-instrument --static"] = 70055376,
            ["hello-cui"] = 1048424,
            ["hello-cui --static"] = 68339344,
            ["orbital-hud"] = 1733944,
            ["orbital-hud --static"] = 68977720,
            ["todo-cui"] = 2242504,
            ["todo-cui --static"] = 80800640,
            ["workbench-studio"] = 2665680,
            ["workbench-studio --static"] = 85268408,
         },
         files = {
            ["cui.a"] = 96070260,
            ["cui.so"] = 42852336,
         },
      },
   },
   validation = {
      browser = {
         examples = {
            ["async-dashboard"] = 22864143,
            ["caffeine-instrument"] = 17585823,
            ["hello-cui"] = 17138493,
            ["orbital-hud"] = 17271024,
            ["orbital-hud-hud"] = 15942112,
            ["todo-cui"] = 19664399,
            ["workbench-studio"] = 23252817,
         },
         files = {
            ["cui.a"] = 39408802,
            ["cui.a gzip -9"] = 10296773,
         },
      },
   },
}
