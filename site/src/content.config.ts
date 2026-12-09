import { defineCollection } from "astro:content";
import { glob } from "astro/loaders";

// `doc/how-to/install-and-build.md` -> `how-to/install-and-build`; `doc/index.md` -> `index`.
const docsId = ({ entry }: { entry: string }) => entry.replace(/\\/g, "/").replace(/\.md$/, "");

const docs = defineCollection({
  loader: glob({ pattern: "**/*.md", base: "./.generated/docs/doc", generateId: docsId }),
});

const skill = defineCollection({
  loader: glob({ pattern: "SKILL.md", base: "./.generated/docs/skills/titan-cui", generateId: () => "titan-cui" }),
});

// ../CHANGELOG.md, staged by scripts/fetch-sources.mjs (never hand-copied).
const changelog = defineCollection({
  loader: glob({ pattern: "CHANGELOG.md", base: "./.generated/docs", generateId: () => "changelog" }),
});

export const collections = { docs, skill, changelog };
