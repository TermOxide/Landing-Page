# TermOxide landing page

The one-page website of [TermOxide](https://github.com/TermOxide/TermOxide), served at [termoxide.dev](https://termoxide.dev). It is a static site built with [Astro](https://astro.build): the build turns the components into plain HTML, and the page runs with or without JavaScript.

## Requirements

- Node.js 22.12 or later.
- pnpm, at the version pinned in `package.json` (`packageManager`).

## Commands

Run them from the root of the repository.

| Command | What it does |
| --- | --- |
| `pnpm install` | Installs the dependencies. |
| `pnpm dev` | Serves the page at `localhost:4321` and reloads it on each change. |
| `pnpm build` | Builds the site into `dist/`. |
| `pnpm preview` | Serves `dist/` to check the build before it goes online. |
| `pnpm astro check` | Checks the types of every component and script. |

## Layout

```text
src/
├── pages/            index.astro (the page), 404.astro, robots.txt.ts
├── layouts/          Base.astro: <head>, header, footer, page-wide scripts
├── components/       building blocks (code block, terminal frame, recording, labels)
│   └── sections/     one file per section of the page
├── data/
│   ├── facts.ts      numbers and links shown on the page
│   ├── status.ts     the items of the Status section
│   ├── captures.ts   the demo recording, its poster frame and descriptions
│   └── code/         Rust sources shown on the page
└── styles/tokens.css colours, type sizes and spacing, light and dark
public/
├── captures/         the hot_reload_app recording (asciinema)
└── images/           logo and preview image for social networks
scripts/captures/     records the demo (see below)
```

The files in `src/data/code/` are exact copies of files from the TermOxide repository and are never edited by hand, so the page only shows code that exists in the framework.

## Deployment

Cloudflare Pages builds every branch pushed to GitHub. Each build gets its own preview address; the `main` branch is served at termoxide.dev. Visitor counts come from Cloudflare Web Analytics, which is turned on from the Pages dashboard (Metrics), not from this repository. It sets no cookie.

## Keeping the page true

The page states facts about the framework, so some of them go stale. The `Page upkeep` workflow updates most of them from TermOxide/TermOxide and, each Monday, keeps one open issue, labelled `page-upkeep`, listing what waits for a person. To print that list locally:

```sh
scripts/update/report.sh
```

It prints nothing while nothing waits. What stays manual (the demo recording, the test count, the "Works today" and "Planned" rows, merging the code PR) is described in [docs/page-upkeep.md](docs/page-upkeep.md), section 9.
