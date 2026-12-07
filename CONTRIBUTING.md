# Contributing

Changes reach `main` through a pull request. Each push to `main` goes live on
termoxide.dev, so `main` is never the place to try something.

## Branches

One change, one short branch from `main`, named `<type>/<domain>/<subject>`, or
`<type>/<subject>` when no domain fits (for example `feat/page-upkeep/inactivity`
or `chore/license`). The type is the one of its commits. Cloudflare Pages builds
a preview of each pushed branch. The branch is deleted once merged.

## Commit messages

[Conventional Commits](https://www.conventionalcommits.org/) on a single line:
`type: subject`, in English, all lowercase, in the imperative, with no final full
stop. No scope and no body.

| Type | Used for |
| --- | --- |
| `feat` | a new part of the page or of the upkeep workflow |
| `fix` | a bug or a statement that is wrong |
| `style` | look and layout only |
| `docs` | documentation |
| `chore` | tooling, dependencies and workflows |

Example: `fix: correct the grammar of the demo recording description`.

## Before opening a pull request

`pnpm astro check` and `pnpm build` must pass (see the README for the commands).
The Check workflow runs both on each pull request.

The files in `src/data/code/` are copies of files from the TermOxide repository
and are never edited by hand.
