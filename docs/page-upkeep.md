# Page upkeep

How the landing page stays true to the framework without anyone editing it by hand, and what is still left to a person.

Status: partly built (Jira EIP-25): the update job and the Monday report run; the framework's signal is not written yet. This file describes the target; it changes with the code.

## 1. In short

The page states facts about TermOxide: which pull requests are in review, which versions it is built on, whether the crate is published, and the code of the demos. These facts change in the framework repository, `TermOxide/TermOxide`. One workflow in this repository, **Page upkeep**, keeps them current:

```mermaid
flowchart LR
  subgraph FW["TermOxide/TermOxide (public)"]
    E["push to dev/trunk<br/>PR opened, closed,<br/>reopened, renamed<br/>crates.io release"] --> N["notify-landing.yml"]
  end
  subgraph LP["TermOxide/Landing-Page (private)"]
    U["update job<br/>reads the facts,<br/>copies the demo code"]
    R["report job<br/>(Mondays)"]
    D["data PR<br/>checked, merged by the job"]
    C["code PR<br/>waits for a person"]
    I["one issue:<br/>what waits for a person"]
  end
  N -- "signal (repository_dispatch)" --> U
  S["every Monday,<br/>or by hand"] --> U
  S --> R
  U -- "live.json changed" --> D
  U -- "copied code changed" --> C
  R --> I
  D --> M["main"]
  C -- "after review" --> M
  M --> CF["Cloudflare Pages<br/>termoxide.dev"]
```

Data that a script can check (counts, versions, states) is updated and merged without a person. Code shown on the page is only proposed: a person checks it before it goes live. What no script can fix (a dead link, a new capture) is listed in one issue.

## 2. Vocabulary

- **Workflow**: a GitHub Actions file in `.github/workflows/` that GitHub runs on certain events.
- **Job**: one independent part of a workflow, with its own steps and its own permissions.
- **Signal**: a `repository_dispatch` event, a call to the GitHub API that starts a workflow in another repository. Here, its type is `framework-changed` and it carries no data.
- **Token**: a password for programs. The framework needs one to send the signal, because its own automatic token (`GITHUB_TOKEN`) only acts on its own repository.
- **Secret**: a value stored encrypted in a repository's settings, readable by its workflows but never shown.
- **Cron**: a fixed schedule for a workflow (here, once a week).
- **Title prefix**: the start of a pull request title, before the first colon: `hot-reload` in `hot-reload: spawn the subprocess`.
- **Stacked pull request**: a pull request whose base branch is the branch of another open pull request, instead of `dev/trunk`. A feature split into many small reviews forms a stack.
- **Data PR**: the pull request the workflow opens to change `src/data/live.json`. It merges it itself.
- **Code PR**: the pull request the workflow opens to change the code copied in `src/data/code/`. A person merges it.
- **Squash**: a merge that turns all the commits of a pull request into one commit on `main`.

## 3. What starts an update

No start carries data: the signal only says that something changed, and each update job reads the framework again. What differs is which jobs run.

```mermaid
flowchart TD
  subgraph FW["TermOxide/TermOxide"]
    E["push to dev/trunk, a pull request<br/>opened, closed, reopened or renamed,<br/>or a crates.io release"] --> N["notify-landing.yml"]
  end
  N -- "repository_dispatch<br/>type framework-changed, no data" --> A["update job only"]
  S["schedule: Mondays 06:17 UTC<br/>no data"] --> B["update job, then report job"]
  H["workflow_dispatch: Run workflow<br/>one input, dry_run"] --> C["update job, then report job"]
  C -. "dry_run ticked" .-> D["merges nothing,<br/>report on the run page,<br/>issue left alone"]
  A & B & C -. "each update job reads<br/>the framework again" .-> G["GitHub API, crates.io"]
```

| Start | When | Covers |
| --- | --- | --- |
| Signal from the framework | A push to `dev/trunk`; a pull request opened, closed, reopened or renamed (a new title can move it to another feature); a release workflow that succeeds (the version reaches crates.io after the push that bumps it) | Most changes, within a minute |
| Weekly cron | Every Monday (time to set when the workflow is written) | What the signal misses (below) |
| By hand | Actions tab → Page upkeep → Run workflow, with an optional dry run that merges nothing and leaves the report issue alone | Testing, or an update wanted right away |

The framework workflow listens to `pull_request_target`, which runs its copy on `dev/trunk`: stacked pull requests and pull requests with a merge conflict send the signal too. It never checks out the pull request's code, which keeps the token safe.

What the signal misses, so the cron catches it up to a week later:

- **Pull requests from forks**: the framework workflow ignores them on purpose. Anyone can open one on the public framework, and each signal starts a run billed to this private repository.
- **A renamed release workflow**: the release trigger names the framework workflows `Publish crates to crates.io` and `Bump workspace crate versions`; renaming either stops it without an error.
- **A lost signal or an expired token**.

Scheduled runs can start late: GitHub delays them under load and may drop some. The freshness check planned for Monday 2026-11-16 at 06:17 UTC started at 15:49 UTC, 9 h 32 later.

Only one run happens at a time: a run that starts while another one works waits for it (`concurrency` in the workflow).

## 4. What the update reads and writes

The update job reads public sources only: the framework repository through the GitHub API, and crates.io. It writes `src/data/live.json`, which nobody edits by hand. The page sections import it.

| Field of `live.json` | Read from | Shown in | What changes on the page |
| --- | --- | --- | --- |
| `published` | crates.io, crate `termoxide` | Hero | "Not published yet" becomes "`termoxide` X.Y on crates.io" |
| `cliPublished` | crates.io, crate `termoxide_cli` | Write this | The install command drops `--git` and installs from crates.io |
| `rsxMerged` | Whether `demos/external_app_rsx/src/main.rs` exists on `dev/trunk` | Hero | The "rsx! in review" label goes once it is merged |
| `inReview` | Open pull requests of the framework (rule in section 5) | Status, "In review" | One row per feature, with its number of open pull requests |
| `versions` | Every `Cargo.toml` of `dev/trunk` | Built on | Versions follow the framework (`0.9.2` shows as `0.9`) |
| `demosOnMain` | Whether `main` of the framework has a `demos/` folder | Write this | The clone command drops `--branch dev/trunk` |

The test count is not in this file: the Hero shows a floor, "450+ tests", written by hand in `src/data/facts.ts` (see section 9).

The update job also copies two source files, compared byte for byte:

| Copy | Source |
| --- | --- |
| `src/data/code/hot_reload_app.rs` | `demos/hot_reload_app/src/lib.rs` on `dev/trunk` |
| `src/data/code/event.rs` | `crates/termoxide_event/src/event.rs` on `dev/trunk` |

"Works today" and "Planned" in the Status section stay hand-written in `src/data/status.ts`.

## 5. The "In review" rule

"In review" lists the big features under review, with their number of open pull requests. The team set what counts; the script applies it in four steps:

```mermaid
flowchart TD
  P["each open pull request<br/>of TermOxide/TermOxide"] --> Q{"internal?<br/>(prefix, label, or no prefix)"}
  Q -- yes --> X["not counted"]
  Q -- no --> G["grouped by title prefix"]
  G --> T{"at least two of the group<br/>stacked on each other?"}
  T -- no --> Y["small feature: not shown"]
  T -- yes --> Z["row shown: display name<br/>+ number of open pull requests"]
```

1. **Stacked**: a pull request is stacked when its base branch is the branch of another open pull request, or when another open pull request is based on its branch.
2. **Internal**: a pull request is internal, and never counted, when:
   - its title prefix is `ci` (or starts with `ci/`), `adr`, `docs`, `demo`, `chore` or `format`;
   - or it has the label `1.type: ci`;
   - or its title has no prefix.

   A pull request missing both the prefix and the label slips through. The team accepts that.
3. **Shown**: a feature (one title prefix) appears when at least two of its non-internal open pull requests are stacked on each other. A lone pull request is a small feature and is not shown. The row shows the number of open pull requests with that prefix.
4. **Name**: the prefix, with dashes turned into spaces and the first letter in upper case (`hot-reload` becomes "Hot reload"). A short table in the script overrides names that need it: `rsx` becomes "rsx!".

A new feature therefore appears by itself as soon as its second stacked pull request is opened, and leaves when its pull requests are merged or closed.

Example, 2026-11-16:

| Stack | Counted | Not counted |
| --- | --- | --- |
| #196 → #236 | Hot reload: 14 | #196 (`adr:`, the written specification) |
| #220 → #227 | Style: 8 | — |
| #199 → #209 | Components: 3, rsx!: 4 | #206 (`demo:`), #209 (no prefix) |
| Not stacked | — | #232 (`ci/crates-publish:`), #177 (`adr:`) |

Not applied yet: the team also wants a pull request that closes an epic issue (label `02.layer: epic`) to count, but labels are not applied reliably yet.

## 6. The data PR

When `live.json` differs from the one on `main`:

```mermaid
flowchart TD
  A["live.json differs from main"] --> B{"data PR already open?"}
  B -- no --> C["branch chore/auto-update/data<br/>from main"]
  B -- yes --> D{"main changed live.json<br/>since?"}
  D -- yes --> E["rebase the branch on main"]
  D -- no --> F["keep the branch"]
  C --> G["commit, push,<br/>open or update the PR"]
  E --> G
  F --> G
  G --> H{"pnpm astro check<br/>and pnpm build pass?"}
  H -- yes --> I["squash-merge into main,<br/>delete the branch"]
  H -- no --> J["PR stays open with a comment;<br/>listed in the Monday report"]
```

1. The job writes it on the branch `chore/auto-update/data`, in a commit `chore: update the page data from the framework`.
   - No data PR open: the branch starts from `main`.
   - A data PR already open: the new commit goes on top of it. If `main` changed `live.json` meanwhile, the branch is first rebased on `main`.
2. It opens the pull request, or updates the open one.
3. It runs `pnpm astro check` and `pnpm build`.
4. Both pass: it squash-merges the pull request into `main` and deletes the branch. Cloudflare Pages then publishes the page.
5. One fails: the pull request stays open with a comment saying which check failed. The Monday report lists it. A person fixes the cause; the next update adds its commit to the same pull request.

There is never more than one data PR open, because the branch name is fixed.

## 7. The code PR

When a copied file differs from its source, the job writes it on the branch `chore/auto-update/code`, in a commit `chore: copy the framework code shown on the page`, and opens or updates the pull request, whose description names the framework commit the files were copied from. **It never merges it.** When the copies match `main` again and nobody added a commit of their own on the branch, it closes the pull request with a comment and deletes the branch.

The sections that show code pick lines by number, and fold some of them. A new version of a file can shift those lines, so a person checks, before merging:

- `from`, `to` and `folds` in `src/components/sections/WriteThis.astro` and `src/components/sections/Input.astro` still point at the right lines;
- the Cloudflare Pages preview of the branch (linked in the pull request) shows the code as expected.

## 8. The Monday report

The report job runs every Monday after the update, and by hand. It keeps **one** open issue, labelled `page-upkeep` and titled "Page upkeep: waiting for a person", listing everything that waits for a person, as checkboxes. When nothing is left, it closes the issue; the next problem opens a new one. The list comes from `scripts/update/report.sh`, which also runs locally (section 13).

It lists:

- dead links on the page (checked with lychee);
- `docs.termoxide.dev` not answering, while the navigation links to it;
- a pull request listed under "Works today" that is no longer merged;
- a feature that left "In review" since last week, to move to "Works today" by hand;
- the source of the recorded demo changed, so its recording should be made again;
- the `#[test]` markers on `dev/trunk` grew by half since the test label was set, so the label can be raised;
- the update job failed since last Monday;
- a data PR left open by a failed check;
- a code PR waiting for a review.

The issue updates itself: a checkbox disappears on the Monday after its cause is gone. Ticking it by hand changes nothing.

"Since last week" starts when the report job of the previous Monday run started, or 7 days ago when there is none. A feature that left "In review" is found by comparing the "In review" list of `live.json` on `main` at that moment with today's, so its line shows for one week.

A dry run writes the report on the run's page (its summary) instead of the issue.

## 9. What stays manual

- **Demo recording**: made with `scripts/captures/gen.sh <path to a TermOxide clone on dev/trunk>`; needs `termoxide`, the `wasm32-wasip2` Rust target, [asciinema](https://asciinema.org) 2 and `python3`. It types two keys and clicks, then writes `public/captures/hot_reload_app.cast`, which every player of the page plays. Check that the description in `src/data/captures.ts` still matches what the recording shows.
- **Test count**: "450+" in `src/data/facts.ts`, the `cargo test` count rounded down to a multiple of 50, raised by hand when the Monday report says the `#[test]` markers grew by half (section 8). Later, the framework is meant to send the exact count (section 12).
- **"Works today" and "Planned"** rows in `src/data/status.ts`.
- **Merging the code PR** (section 7).

## 10. The token

| | |
| --- | --- |
| Type | Fine-grained personal access token |
| Held by | Enoal Fauchille-Bolle, in charge of this system. Any member with write access to this repository can replace it |
| Resource owner | The `TermOxide` organisation |
| Repository access | `TermOxide/Landing-Page` only |
| Permission | Contents: Read and write (required by `POST /repos/{owner}/{repo}/dispatches`, GitHub docs, "Permissions required for fine-grained personal access tokens") |
| Stored as | Secret `LANDING_DISPATCH_TOKEN` in `TermOxide/TermOxide` (Settings → Secrets and variables → Actions), added by a framework admin |
| Expires | On the date chosen when it is created (1 to 366 days) |

**When it expires** nothing breaks: the framework workflow fails to send the signal, and the weekly cron still updates the page. GitHub emails the holder before expiry.

**To renew or replace it**:

1. Create a new fine-grained token with the values above (GitHub → Settings → Developer settings → Personal access tokens → Fine-grained tokens).
2. If the organisation requires approval, wait for an owner to approve it.
3. Replace the value of the secret `LANDING_DISPATCH_TOKEN` in `TermOxide/TermOxide`.
4. Push to `dev/trunk`, or run the framework workflow by hand, and check that a Page upkeep run starts here.
5. Delete the old token.

A GitHub App could replace the personal token later without any change on this side (section 12).

## 11. What to do when…

**The update job failed.** Open the failed run (Actions tab → Page upkeep) and read the failed step. A failure while reading the framework is often temporary: run the workflow again by hand.

**A data PR stays open.** Its comment names the failed check. Run the same check locally (`pnpm astro check` or `pnpm build`) on the PR branch, fix the cause on `main`, then run the workflow by hand: it rebases the branch and tries again.

**The framework changed and nothing happened here.**
1. In `TermOxide/TermOxide`, check that `notify-landing.yml` ran on that push, pull request or release. A pull request from a fork does not send the signal (section 3); the Monday run catches it up.
2. If it ran but printed that the secret is missing, the secret was not added.
3. If the call answered `404`, the token is expired, revoked, lacks access to this repository, or names the wrong resource owner (GitHub docs, "Troubleshooting the REST API"). Replace it (section 10).
4. Otherwise, run Page upkeep by hand.

**The Monday run is late.** Expected: GitHub delays scheduled runs under load, by up to several hours. Nothing to do.

## 12. Planned changes

- **Exact test count**: sent by the framework, for example from its coverage job, which already runs the tests on each push to `dev/trunk`. It would replace "450+".
- **Epics in "In review"**: once the team applies labels reliably (section 5).
- **GitHub App** instead of a personal token: no person attached and short-lived tokens.

## 13. Running it by hand

- **On GitHub**: Actions tab → Page upkeep → Run workflow, on `main`. Tick "dry run" to open or update the pull requests without merging the data PR, and to read the report on the run's page without changing the issue. To try a changed workflow before it reaches `main`, run it on its branch:

  ```sh
  gh workflow run page-upkeep.yml --ref <branch> -f dry_run=true
  ```

  GitHub only starts a workflow by hand when a file of that name is on `main`, the default branch (GitHub docs, "Events that trigger workflows", `workflow_dispatch`).
- **Locally**, from the repository root, with Node 24 and `tar`:

  ```sh
  node scripts/update/collect.ts
  ```

  It rewrites `src/data/live.json` and the copies in `src/data/code/` and prints the framework commits the copies come from, or writes nothing and prints why. `git diff` then shows what changed. `GH_TOKEN` or `GITHUB_TOKEN`, when set, raises the GitHub API rate limit.

  The report, with `git`, `curl`, `tar`, Node 24 and `gh` logged in:

  ```sh
  scripts/update/report.sh
  ```

  It prints the issue's text, or nothing when nothing waits. It only reads; without lychee's output it leaves the links out.
