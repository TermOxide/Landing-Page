#!/usr/bin/env bash
# Compares the facts the page states with the TermOxide repository and prints
# one Markdown checklist line per fact that no longer holds. Prints nothing
# when the page is still true. The facts scripts/update/collect.ts writes (the
# copied code, versions, "In review", the clone command) are not checked here.
# Run from the repository root:
#
#   scripts/freshness/check.sh
#
# Needs bash, curl, tar, node 24 and an authenticated gh. The weekly workflow
# .github/workflows/page-freshness.yml turns the output into an issue.
set -uo pipefail

repo=TermOxide/TermOxide
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

stale() { printf -- '- [ ] %s\n' "$1"; }

# The download of dev/trunk serves the test check.
if ! curl -sfL "https://codeload.github.com/$repo/tar.gz/refs/heads/dev/trunk" | tar xz -C "$tmp" --strip-components=1; then
  stale "Could not download \`dev/trunk\` of $repo: the test check did not run."
  trunk=""
else
  trunk=$tmp
fi

# 1. Pull requests cited under "Works today" must be merged. Read from the
# same data the page uses.
node --input-type=module -e '
  const { status } = await import("./src/data/status.ts");
  const { links } = await import("./src/data/facts.ts");
  const seen = new Map();
  const add = (text, expected, label) => {
    for (const m of text.matchAll(/(?:\/pull\/|#)(\d+)(?:\s+to\s+#(\d+))?/g)) {
      const last = m[2] ? Number(m[2]) : Number(m[1]);
      for (let n = Number(m[1]); n <= last; n++) seen.set(n, [expected, label]);
    }
  };
  for (const group of status.filter((group) => group.tone === "works"))
    for (const item of group.items) add(`${item.href ?? ""} ${item.where ?? ""}`, "MERGED", `${group.title}: ${item.text}`);
  add(links.mainLoop, "MERGED", "links.mainLoop in src/data/facts.ts");
  for (const [n, [expected, label]] of seen) console.log(`${n}\t${expected}\t${label}`);
' | while IFS=$'\t' read -r number expected label; do
  state=$(gh pr view "$number" -R "$repo" --json state --jq .state 2>/dev/null) || {
    stale "Could not read the state of PR #$number."
    continue
  }
  if [[ $state != "$expected" ]]; then
    stale "PR #$number is $state, the page expects $expected (\"$label\")."
  fi
done

# 2. Test count. Counting #[test] markers is not the cargo test count, so the
# check compares with the marker count taken when testsOnTrunk was set:
# 317 markers for 278 tests, dev/trunk at 0cc8506d. Update both together.
markers_when_counted=317
if [[ -n $trunk ]]; then
  markers=$(grep -rhoE '#\[(tokio::)?test' --include='*.rs' "$trunk" | wc -l)
  if ((markers != markers_when_counted)); then
    stale "dev/trunk now has $markers test markers against $markers_when_counted when \`testsOnTrunk\` was set: run cargo test, update \`testsOnTrunk\` in src/data/facts.ts and \`markers_when_counted\` in this script."
  fi
fi

# 3. Changes the page waits for.
if curl -sfI -m 10 https://docs.termoxide.dev >/dev/null; then
  stale "docs.termoxide.dev is online: add the Docs link to \`nav\` in src/data/facts.ts."
fi
