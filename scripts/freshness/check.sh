#!/usr/bin/env bash
# Compares the facts the page states with the TermOxide repository and prints
# one Markdown checklist line per fact that no longer holds. Prints nothing
# when the page is still true. Run from the repository root:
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

# One download of dev/trunk serves the code, version and test checks.
if ! curl -sfL "https://codeload.github.com/$repo/tar.gz/refs/heads/dev/trunk" | tar xz -C "$tmp" --strip-components=1; then
  stale "Could not download \`dev/trunk\` of $repo: the code, version and test checks did not run."
  trunk=""
else
  trunk=$tmp
fi

# 1. Pull requests. Those cited under "Works today" must be merged, every
# other one must still be open. Read from the same data the page uses.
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
  for (const group of status)
    for (const item of group.items)
      add(`${item.href ?? ""} ${item.where ?? ""}`, group.tone === "works" ? "MERGED" : "OPEN", `${group.title}: ${item.text}`);
  add(links.mainLoop, "MERGED", "links.mainLoop in src/data/facts.ts");
  add(links.rsxDemo, "OPEN", "links.rsxDemo in src/data/facts.ts and the rsx! tab of Write this");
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

# 2. Code shown verbatim: src/data/code/<file> against its source.
same_as() {
  local copy=$1 source=$2 where=$3
  if [[ ! -f $source ]]; then
    stale "\`$where\` no longer exists: \`src/data/code/$copy\` has no source."
  elif ! cmp -s "$source" "src/data/code/$copy"; then
    stale "\`src/data/code/$copy\` no longer matches \`$where\`: copy it again and check the line numbers and folds (README, Keeping the page true, step 2)."
  fi
}
if [[ -n $trunk ]]; then
  same_as external_app.rs "$trunk/demos/external_app/src/main.rs" "demos/external_app/src/main.rs on dev/trunk"
  same_as event.rs "$trunk/crates/termoxide_event/src/event.rs" "crates/termoxide_event/src/event.rs on dev/trunk"
fi
# The rsx demo comes from PR #206 while it is open, from dev/trunk once merged.
rsx_path=demos/external_app_rsx/src/main.rs
rsx_head=$(gh pr view 206 -R "$repo" --json state,headRefOid --jq 'select(.state == "OPEN") | .headRefOid' 2>/dev/null)
if [[ -n $rsx_head ]]; then
  if curl -sfL "https://raw.githubusercontent.com/$repo/$rsx_head/$rsx_path" -o "$tmp/rsx.rs"; then
    same_as external_app_rsx.rs "$tmp/rsx.rs" "$rsx_path in PR #206"
  else
    stale "Could not download \`$rsx_path\` from PR #206."
  fi
elif [[ -n $trunk ]]; then
  same_as external_app_rsx.rs "$trunk/$rsx_path" "$rsx_path on dev/trunk"
fi

# 3. Versions in the Built on section against every Cargo.toml of dev/trunk.
# "0.9" on the page matches "0.9.2" in a Cargo.toml: only the shown parts count.
if [[ -n $trunk ]]; then
  grep -oE 'term: "[a-z_]+ [0-9.]+"' src/components/sections/BuiltOn.astro | sed -E 's/term: "(.*)"/\1/' |
    while read -r crate shown; do
      parts=$(tr -cd . <<<"$shown" | wc -c)
      found=$(find "$trunk" -name Cargo.toml -exec grep -hE "^\s*$crate\s*=" {} + |
        grep -oE '"[0-9][0-9.]*"' | tr -d '"' | cut -d. -f1-$((parts + 1)) | sort -u | paste -sd, -)
      if [[ -z $found ]]; then
        stale "\`$crate\` no longer appears in any Cargo.toml of dev/trunk (Built on shows $shown)."
      elif [[ $found != "$shown" ]]; then
        stale "Built on shows $crate $shown, dev/trunk uses $found (src/components/sections/BuiltOn.astro)."
      fi
    done
fi

# 4. Test count. Counting #[test] markers is not the cargo test count, so the
# check compares with the marker count taken when testsOnTrunk was set:
# 317 markers for 278 tests, dev/trunk at 0cc8506d. Update both together.
markers_when_counted=317
if [[ -n $trunk ]]; then
  markers=$(grep -rhoE '#\[(tokio::)?test' --include='*.rs' "$trunk" | wc -l)
  if ((markers != markers_when_counted)); then
    stale "dev/trunk now has $markers test markers against $markers_when_counted when \`testsOnTrunk\` was set: run cargo test, update \`testsOnTrunk\` in src/data/facts.ts and \`markers_when_counted\` in this script."
  fi
fi

# 5. Changes the page waits for.
if gh api "repos/$repo/contents/demos?ref=main" --silent 2>/dev/null; then
  stale "\`main\` now has \`demos/\`: drop \`--branch dev/trunk\` from the clone command (README, Keeping the page true, step 4)."
fi
if curl -sfI -m 10 https://docs.termoxide.dev >/dev/null; then
  stale "docs.termoxide.dev is online: add the Docs link to \`nav\` in src/data/facts.ts."
fi
