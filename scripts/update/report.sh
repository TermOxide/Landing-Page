#!/usr/bin/env bash
# Prints the body of the Monday report issue (docs/page-upkeep.md, section 8):
# one Markdown checkbox per thing that waits for a person. Prints nothing when
# nothing waits. It never changes the page. Run from the repository root, in a
# clone with the history of main:
#
#   scripts/update/report.sh
#
# Needs bash, git, curl, tar, node 24 and an authenticated gh. The Page upkeep
# workflow sets three optional variables:
#
# - LINKS_REPORT and LINKS_EXIT: lychee's Markdown output and exit code. Unset,
#   the links are not checked.
# - UPDATE_RESULT: the result of this run's update job. Unset, only earlier
#   runs count.
set -uo pipefail

repo=TermOxide/TermOxide
site=https://github.com/$repo
workflow=page-upkeep.yml
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

lines=$tmp/lines.md
: >"$lines"
stale() { printf -- '- [ ] %s\n' "$1" >>"$lines"; }

# "Since last week" starts when the report job of the previous scheduled run
# on main started, so a Monday GitHub skipped is still covered and the update
# that ran just before it is not counted twice. 7 days ago without one.
previous=$(gh run list --workflow "$workflow" --branch main --event schedule --status completed --limit 5 \
  --json databaseId --jq ".[] | select(.databaseId != ${GITHUB_RUN_ID:-0}) | .databaseId" 2>/dev/null | head -1)
since=""
if [[ -n $previous ]]; then
  since=$(gh run view "$previous" --json jobs --jq '.jobs[] | select(.name == "report") | .startedAt // empty' 2>/dev/null)
fi
if [[ -z $since ]]; then
  since=$(date -u -d '7 days ago' +%Y-%m-%dT%H:%M:%SZ)
fi

# 1. Pull requests cited under "Works today" must be merged. Read from the
# same data the page uses.
node --input-type=module -e '
  const { status } = await import("./src/data/status.ts");
  const { links } = await import("./src/data/facts.ts");
  const seen = new Map();
  const add = (text, label) => {
    for (const m of text.matchAll(/(?:\/pull\/|#)(\d+)(?:\s+to\s+#(\d+))?/g)) {
      const last = m[2] ? Number(m[2]) : Number(m[1]);
      for (let n = Number(m[1]); n <= last; n++) seen.set(n, label);
    }
  };
  for (const group of status.filter((group) => group.tone === "works"))
    for (const item of group.items) add(`${item.href ?? ""} ${item.where ?? ""}`, `${group.title}: ${item.text}`);
  add(links.mainLoop, "links.mainLoop in src/data/facts.ts");
  for (const [n, label] of seen) console.log(`${n}\t${label}`);
' >"$tmp/works.tsv" || stale "Could not read \"Works today\" from src/data/status.ts: its pull requests were not checked."
while IFS=$'\t' read -r number label; do
  state=$(gh pr view "$number" -R "$repo" --json state --jq .state 2>/dev/null) || {
    stale "Could not read the state of PR #$number."
    continue
  }
  if [[ $state != MERGED ]]; then
    stale "PR #$number is $state, the page lists it under \"$label\"."
  fi
done <"$tmp/works.tsv"

# 2. Features that left "In review": their names in live.json on main as of
# the previous report, against today's.
in_review() {
  git show "$1:src/data/live.json" 2>/dev/null |
    node -e 'let s = ""; process.stdin.on("data", (d) => (s += d)).on("end", () => {
      for (const f of (s ? JSON.parse(s).inReview : null) ?? []) console.log(f.name);
    })'
}
before=$(git rev-list -1 --before="$since" origin/main 2>/dev/null)
if [[ -n $before ]]; then
  in_review origin/main | sort >"$tmp/now"
  in_review "$before" | sort >"$tmp/before"
  while read -r name; do
    stale "$name left \"In review\" since last week: if its pull requests were merged, add it to \"Works today\" in src/data/status.ts."
  done < <(comm -23 "$tmp/before" "$tmp/now")
fi

# 3. Mouse demo capture. The commit is the last one that touched the demo
# when its capture was recorded; update it with the capture.
mouse_demo=demos/external_app_mouse
mouse_when_recorded=b8b9347e7d01d51562b4b6205a0cad8a8b8ef344
mouse_now=$(gh api "repos/$repo/commits?sha=dev/trunk&path=$mouse_demo&per_page=1" --jq '.[0].sha' 2>/dev/null)
if [[ -z $mouse_now ]]; then
  stale "Could not read the last commit of \`$mouse_demo\` on dev/trunk: the mouse capture was not checked."
elif [[ $mouse_now != "$mouse_when_recorded" ]]; then
  stale "\`$mouse_demo\` changed on dev/trunk ([\`${mouse_now:0:7}\`]($site/commit/$mouse_now)) since its capture: record the captures again (README, step 3), then set \`mouse_when_recorded\` in scripts/update/report.sh."
fi

# 4. Test count. The Hero shows a floor ("450+"), true while tests are only
# added, so the check speaks only once the #[test] markers have grown by half
# since it was set: 463 markers for 461 tests, dev/trunk at 42372fc. Update
# both together.
markers_when_counted=463
mkdir "$tmp/trunk"
if curl -sfL "https://codeload.github.com/$repo/tar.gz/refs/heads/dev/trunk" | tar xz -C "$tmp/trunk" --strip-components=1; then
  markers=$(grep -rhoE '#\[(tokio::)?test' --include='*.rs' "$tmp/trunk" | wc -l)
  if ((markers * 2 >= markers_when_counted * 3)); then
    stale "dev/trunk now has $markers test markers, half again the $markers_when_counted counted when \`testsOnTrunk\` was set: run cargo test, raise \`testsOnTrunk\` in src/data/facts.ts and update \`markers_when_counted\` in scripts/update/report.sh."
  fi
else
  stale "Could not download \`dev/trunk\` of $repo: the test count was not checked."
fi

# 5. Documentation site, which the Docs link in the navigation points to.
if ! curl -sfI -m 10 https://docs.termoxide.dev >/dev/null; then
  stale "docs.termoxide.dev does not answer: the Docs link in \`nav\` (src/data/facts.ts) leads nowhere."
fi

# 6. Update job failures since last week (docs/page-upkeep.md, section 11).
if [[ ${UPDATE_RESULT:-} == failure ]]; then
  run_url="${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-TermOxide/Landing-Page}/actions/runs/${GITHUB_RUN_ID:-}"
  stale "The update job failed in this run ([run]($run_url)): open it and read the failed step."
fi
gh run list --workflow "$workflow" --branch main --status failure --limit 50 --json databaseId,createdAt,url \
  --jq ".[] | select(.createdAt >= \"$since\" and .databaseId != ${GITHUB_RUN_ID:-0}) | [.databaseId, .createdAt, .url] | @tsv" \
  >"$tmp/failed.tsv" 2>/dev/null || stale "Could not list the failed runs of $workflow."
while IFS=$'\t' read -r id created url; do
  if [[ $(gh run view "$id" --json jobs --jq '.jobs[] | select(.name == "update") | .conclusion' 2>/dev/null) == failure ]]; then
    stale "The update job failed on ${created%T*} ([run]($url)): open it and read the failed step."
  fi
done <"$tmp/failed.tsv"

# 7. Pull requests the update left for a person (docs/page-upkeep.md,
# sections 6, 7 and 11).
data_pr=$(gh pr list --head chore/auto-update/data --state open --json number,url --jq '.[0] | select(.) | "\(.number)\t\(.url)"' 2>/dev/null)
if [[ -n $data_pr ]]; then
  stale "Data PR [#${data_pr%%$'\t'*}](${data_pr#*$'\t'}) is still open, which happens when a check failed: its last comment names the check."
fi
code_pr=$(gh pr list --head chore/auto-update/code --state open --json number,url --jq '.[0] | select(.) | "\(.number)\t\(.url)"' 2>/dev/null)
if [[ -n $code_pr ]]; then
  stale "Code PR [#${code_pr%%$'\t'*}](${code_pr#*$'\t'}) waits for a review: check the lines the sections show, then merge it (docs/page-upkeep.md, section 7)."
fi

# 8. Dead links, from lychee.
links=""
if [[ -n ${LINKS_EXIT:-} && $LINKS_EXIT != 0 && -s ${LINKS_REPORT:-} ]]; then
  stale "The built page has dead links, listed below."
  links=$LINKS_REPORT
fi

if [[ -s $lines ]]; then
  echo "These wait for a person. Each Monday the Page upkeep workflow writes this list again and closes the issue once it is empty, so ticking a box changes nothing (docs/page-upkeep.md, section 8)."
  echo
  cat "$lines"
  if [[ -n $links ]]; then
    echo
    echo "Dead links on the built page:"
    echo
    cat "$links"
  fi
fi
