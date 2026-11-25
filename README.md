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
├── components/       building blocks (code block, tabs, terminal frame, labels)
│   └── sections/     one file per section of the page
├── data/
│   ├── facts.ts      numbers and links shown on the page
│   ├── status.ts     the items of the Status section
│   ├── captures.ts   alt texts of the captures
│   └── code/         Rust sources shown on the page
├── assets/captures/  still captures, converted to WebP at build time
└── styles/tokens.css colours, type sizes and spacing, light and dark
public/
├── captures/         the external_app recording (GIF)
└── images/           logo and preview image for social networks
scripts/captures/     records the captures (see below)
```

The files in `src/data/code/` are exact copies of files from the TermOxide repository and are never edited by hand, so the page only shows code that exists in the framework. The component that shows each file says which commit it was copied from.

## Deployment

Cloudflare Pages builds every branch pushed to GitHub. Each build gets its own preview address; the `main` branch is served at termoxide.dev. Visitor counts come from Cloudflare Web Analytics, which is turned on from the Pages dashboard (Metrics), not from this repository. It sets no cookie.

## Keeping the page true

The page states facts about the framework, so some of them go stale. Each Monday, the `Page freshness` workflow compares them with TermOxide/TermOxide and keeps one open issue, labelled `page-freshness`, that lists what to update. It never changes the page. The automatic updates planned in Jira EIP-25 are described in [docs/page-upkeep.md](docs/page-upkeep.md). To run the same check locally:

```sh
scripts/freshness/check.sh
```

It prints nothing while the page is still true. Before a release of the page:

1. **Test count**: the Hero shows `testsOnTrunk` (in `src/data/facts.ts`) followed by "+". Raise it, rounded down to a multiple of 50, when the check reports that the test markers grew by half.
2. **Code**: if a demo or `event.rs` changed, copy the new file into `src/data/code/`, update the commit named in the section that shows it, and check the line numbers and folds still match.
3. **Captures**: record them again with

   ```sh
   scripts/captures/gen.sh <path to a TermOxide clone on dev/trunk>
   ```

   It needs `cargo`, [VHS](https://github.com/charmbracelet/vhs) and `python3`. The `ticks:` counter depends on timing, so check that the light and dark stills show the same value, and that the alt texts in `src/data/captures.ts` describe what the captures show.
4. **Clone command**: the Write this section clones `--branch dev/trunk` because `main` has no `demos/` folder. Set `demosOnMain` to `true` in `src/data/live.json` once `main` has it.
5. **Navigation**: a Docs link goes into `nav` in `src/data/facts.ts` once docs.termoxide.dev is online.
