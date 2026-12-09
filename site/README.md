# cui.titan-lang.dev

Source for [cui.titan-lang.dev](https://cui.titan-lang.dev): the `titan-cui` manual (built from `../doc/`), the agent skill (`../skills/titan-cui/SKILL.md`), the changelog (`../CHANGELOG.md`), and a landing page with the six examples. It uses the [`@titan-lang/cassini`](https://github.com/mascarenhas/titan-lang-dev/tree/main/packages/cassini) theme and components from titan-lang.dev, and deploys to the assets-only Cloudflare Worker `titan-cui`.

## Prerequisites

Node.js `>=22.23.4` with `npm`. `scripts/shots.mjs` also needs a Chromium or `chrome-headless-shell` executable in `TITAN_CHROME`.

## Build

Run from this directory:

```sh
node scripts/fetch-sources.mjs   # must run before the first `npm ci`
npm ci
npm run build                    # Astro site + Pagefind index, into dist/
npm run verify                   # brand contrast, links/fragments/assets, screenshots, Cloudflare limits
node scripts/shots.mjs           # every route in Chromium: no console errors, Pagefind answers, PNGs
npm run dev                      # local preview with live reload
```

`fetch-sources.mjs` uses only Node built-ins. It downloads the commit tarballs pinned in `sources.json` (Cassini, the Titan TextMate grammar, and the Titan crest) into the gitignored `.generated/cache/`. It copies Cassini's web fonts into `public/fonts/`, and stages `../doc/`, the skill and `../CHANGELOG.md` into `.generated/docs/`. `package.json` installs Cassini from `file:.generated/cassini`, so `npm ci` fails until the script has run. Every build re-stages the docs, so edits to `../doc/` show up on the next `npm run build` or `npm run dev`.

The staged docs always come from this checkout, never from a branch. `fetch-sources.mjs` records the checkout commit (`GITHUB_SHA` in CI, else `git rev-parse HEAD`) in `.generated/sources.stamp.json`, and every link into the repository (source files, the skill's Markdown, the examples) names that commit. `verify-site` fails on a repository link at any other ref.

To build against local checkouts of the pinned sources:

```sh
CASSINI_LOCAL_DIR=~/Code/titan-lang-dev \
VSCODE_TITAN_LOCAL_DIR=~/Code/vscode-titan \
TITAN_LOCAL_DIR=~/Code/titan \
npm run build
```

Cassini and Titan are copied from the working tree. To read a commit instead, set `CASSINI_LOCAL_REF` or `TITAN_LOCAL_REF`. vscode-titan is always read with `git archive` (default: the pinned ref; override with `VSCODE_TITAN_LOCAL_REF`). If you change Cassini's dependencies, run `npm install` to refresh `package-lock.json`.

## How the site is assembled

- The sidebar and reading order come from the four `## Part … — …` tables in `../doc/index.md`. A page only appears in navigation if it is listed in one of those tables; `verify-site` fails on unlisted pages.
- Links between Markdown files become site routes: `doc/x/y.md` → `/docs/x/y/`, `doc/index.md` → `/docs/`, `skills/titan-cui/SKILL.md` → `/skill/`, `CHANGELOG.md` → `/changelog/`. Other repository paths (`src/…`, `examples/…`, `LICENSE`) link to GitHub at the checkout commit. The mapping lives in `src/routes.mjs`.
- The landing page's examples come from `src/content/site/examples.json`; each needs `public/shots/<id>.webp`. `make site-shots` (repository root) refreshes them from `make screenshot` as lossless WebP. Both `make site-shots` and `verify-site` cap them at 2 MiB (2,097,152 bytes) in total.
- Mermaid code fences render to SVG at build time. `$…$` math is not typeset.
- `src/styles/brand.css` overrides only Cassini's seven `--brand-*` tokens. `npm run verify:contrast` enforces that, and also checks WCAG contrast in both themes.
- The code blocks are checked separately, by `make doc-check` at the repository root (`../scripts/doc_snippets.lua`): it checks public signatures and type-checks eligible Titan blocks in the manual, README and skill for their declared targets; explicitly marked `nocheck` blocks are skipped.

## Releasing

1. Bump `cui.version` (and `cui.titanSeries`/`cui.titanMinimum` if the Titan requirement changed) in `sources.json`, and add the release to `../CHANGELOG.md`.
2. If the install commands changed, update `src/content/site/install.json`.
3. Open a PR; the site builds and verifies on every PR that touches its inputs (see [Deployment](#deployment)).

## Deployment

`.github/workflows/site.yml` builds and verifies the site with no credentials, and uploads it as the `site-dist` artifact. It runs on pushes to `main` and on pull requests (forks included) that touch `site/`, `doc/`, `skills/titan-cui/SKILL.md`, `CHANGELOG.md` or the workflow itself, and on manual runs (`workflow_dispatch`) from any branch.

Deploying is opt-in. Both deploy jobs reuse that artifact and run only when the repository variable `CUI_SITE_DEPLOY` is `true`. `preview` runs for pull requests from branches of this repository (never forks) and uploads a preview version (`wrangler versions upload --preview-alias pr-<N>`). `production` runs `wrangler deploy` for pushes to `main` and for manual runs dispatched from `main`; a manual run from another branch only builds. They run in the protected environments `cui-site-preview` and `cui-site-production`, which should require a reviewer, and use the secret `CF_API_TOKEN` and the variable `CF_ACCOUNT_ID`.

`wrangler.jsonc` deliberately omits `routes`, which preserves the dashboard-managed Custom Domain `cui.titan-lang.dev`. It also sets `workers_dev: false` and `preview_urls: true`. A preview upload reads the Worker's Preview URLs setting but does not change it. So before the first PR that needs a preview, either deploy once from `main` or enable **Preview URLs** in the Cloudflare dashboard.
