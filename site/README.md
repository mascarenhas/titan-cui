# cui.titan-lang.dev (placeholder)

The documentation site for titan-cui is built in Phase 3, modeled on `mk.titan-lang.dev` (`mascarenhas/mk`, `site/`):

- Astro 7 + `@titan-lang/cassini` theme + Pagefind search, deployed as an assets-only Cloudflare Worker (`wrangler.jsonc` with `"name": "titan-cui"`, custom domain `cui.titan-lang.dev`, PR preview URLs).
- Content is fetched from this repository: every page under `doc/**` (Diátaxis: `tutorials/`, `how-to/`, `explanation/`, `reference/`) and `skills/titan-cui/SKILL.md`. Each Markdown page has one H1, which becomes its title.
- `scripts/fetch-sources.mjs` stages `doc/` and the skill into `site/.generated/`; `scripts/verify-site.mjs` checks links, fragments, and that every `doc/**.md` has a page.

Until then, read the Markdown in `doc/` directly.
