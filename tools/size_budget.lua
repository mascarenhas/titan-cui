-- Size baselines for `scripts/build_cui.lua size-report` (bytes), per build profile and
-- per platform ("browser" for --target browser), written by `size-report --record` from
-- a clean build and committed. Sizes are never compared across profiles or platforms.
-- An example program more than 10% over its baseline fails the report; the provider's
-- files are reported against theirs, and the browser cui.a must stay under 12 MiB gzip -9.
return {
   production = {
      browser = {
         examples = {
            ["async-dashboard"] = 20881716,
            ["caffeine-instrument"] = 17211646,
            ["hello-cui"] = 16750980,
            ["orbital-hud"] = 16904026,
            ["todo-cui"] = 19004635,
            ["workbench-studio"] = 20996223,
         },
         files = {
            ["cui.a"] = 37385530,
            ["cui.a gzip -9"] = 10086850,
         },
      },
      linux = {
         examples = {
            ["async-dashboard"] = 2422728,
            ["caffeine-instrument"] = 1491200,
            ["hello-cui"] = 1050528,
            ["hello-cui --static"] = 64745288,
            ["orbital-hud"] = 1668888,
            ["todo-cui"] = 2198216,
            ["workbench-studio"] = 2522608,
         },
         files = {
            ["cui.a"] = 79243584,
            ["cui.so"] = 35501160,
         },
      },
   },
}
