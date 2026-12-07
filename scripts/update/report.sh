#!/usr/bin/env bash
# Prints the body of the report issue (docs/page-upkeep.md, section 8):
# one Markdown checkbox per thing that waits for a person, then a hidden note
# (an HTML comment) that the next run reads. Prints only the note when nothing
# waits. It never changes the page. Run from the repository root, in a clone
# with the history of main:
#
#   scripts/update/report.sh
#
# Needs bash, git, curl, tar, node 24 and an authenticated gh. The Page upkeep
# workflow sets three optional variables:
#
# - LINKS_REPORT and LINKS_EXIT: lychee's Markdown output and exit code. Unset,
#   the links are not checked.
# - UPDATE_RESULT: the result of this run's update job. Unset, the latest
#   finished run on main counts.
set -uo pipefail

repo=TermOxide/TermOxide
site=https://github.com/$repo
workflow=page-upkeep.yml
issue_label=page-upkeep
note_start='<!-- page-upkeep main='
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

lines=$tmp/lines.md
: >"$lines"
stale() { printf -- '- [ ] %s\n' "$1" >>"$lines"; }

# The latest report issue, open or closed. Its note gives the commit of main
# the previous report read; its unticked lines about features that left
# "In review" are kept until a person ticks them.
gh issue list --state all --label "$issue_label" --limit 1 --json body --jq '.[0].body // empty' 2>/dev/null |
  tr -d '\r' >"$tmp/previous.md"
read_before=$(sed -n "s/^$note_start\([0-9a-f]\{40\}\) -->\$/\1/p" "$tmp/previous.md" | head -1)
read_now=$(git rev-parse origin/main 2>/dev/null)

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

# 2. Features that left "In review". Only a person can tell whether one goes
# to "Works today", so its line stays until a person ticks it: the unticked
# ones of the previous report come back as they are, and the names in
# live.json on main as of the previous report are compared with today's.
left_review='left "In review": if its pull requests were merged, add it to "Works today" in src/data/status.ts, then tick this box.'
grep -F -e "$left_review" "$tmp/previous.md" | grep '^- \[ \] ' >>"$lines"
in_review() {
  git show "$1:src/data/live.json" 2>/dev/null |
    node -e 'let s = ""; process.stdin.on("data", (d) => (s += d)).on("end", () => {
      for (const f of (s ? JSON.parse(s).inReview : null) ?? []) console.log(f.name);
    })'
}
# A previous report written before the note existed: main as of 7 days ago.
before=${read_before:-$(git rev-list -1 --before='7 days ago' origin/main 2>/dev/null)}
if [[ -z $read_now ]]; then
  stale "Could not read origin/main: features that left \"In review\" were not checked."
elif [[ -n $before ]] && ! git cat-file -e "$before^{commit}" 2>/dev/null; then
  stale "Commit \`${before:0:7}\`, read by the previous report, is no longer in main: features that left \"In review\" since then were not checked."
elif [[ -n $before ]]; then
  in_review "$read_now" | sort >"$tmp/now"
  in_review "$before" | sort >"$tmp/before"
  while read -r name; do
    stale "$name $left_review"
  done < <(comm -23 "$tmp/before" "$tmp/now")
fi

# 3. Demo recording. The commit is the last one that touched the demo when
# it was recorded; update it with the recording.
demo=demos/hot_reload_app
demo_when_recorded=722e0f5dbba62e9dd8e86e094aee65ce12d0df0e
demo_now=$(gh api "repos/$repo/commits?sha=dev/trunk&path=$demo&per_page=1" --jq '.[0].sha' 2>/dev/null)
if [[ -z $demo_now ]]; then
  stale "Could not read the last commit of \`$demo\` on dev/trunk: the demo recording was not checked."
elif [[ $demo_now != "$demo_when_recorded" ]]; then
  stale "\`$demo\` changed on dev/trunk ([\`${demo_now:0:7}\`]($site/commit/$demo_now)) since it was recorded: record it again (docs/page-upkeep.md, section 9), then set \`demo_when_recorded\` in scripts/update/report.sh."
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

# 6. The latest update job on main failed (docs/page-upkeep.md, section 10).
# A failure that a later run fixed needs nobody, so it is not listed.
if [[ -n ${UPDATE_RESULT:-} ]]; then
  update_result=$UPDATE_RESULT
  update_url="${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-TermOxide/Landing-Page}/actions/runs/${GITHUB_RUN_ID:-}"
else
  latest=$(gh run list --workflow "$workflow" --branch main --status completed --limit 1 --json databaseId,url \
    --jq '.[0] | select(.) | "\(.databaseId)\t\(.url)"' 2>/dev/null)
  update_url=${latest#*$'\t'}
  update_result=$([[ -n $latest ]] && gh run view "${latest%%$'\t'*}" --json jobs \
    --jq '.jobs[] | select(.name == "update") | .conclusion' 2>/dev/null)
fi
if [[ $update_result == failure ]]; then
  stale "The latest update job failed ([run]($update_url)): open it and read the failed step."
fi

# 7. Pull requests the update left for a person (docs/page-upkeep.md,
# sections 6, 7 and 10).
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

# 9. GitHub stops the schedule of a public repository after 60 days without
# activity (docs/page-upkeep.md, section 10). Its docs do not say what counts,
# so the last commit on main stands for it, with 15 days to react.
last_commit=$(git log -1 --format=%ct origin/main 2>/dev/null)
if [[ -n $last_commit ]]; then
  idle_days=$(( ($(date +%s) - last_commit) / 86400 ))
  if (( idle_days >= 45 )); then
    stale "No commit on main for $idle_days days: GitHub stops the schedule of this workflow after 60 days without activity. Merge a pending pull request or commit to main (docs/page-upkeep.md, section 10)."
  fi
fi

if [[ -s $lines ]]; then
  echo "These wait for a person. Each run of the Page upkeep workflow writes this list again and closes the issue once it is empty. Tick a line about a feature that left \"In review\" once it is handled: the next run drops it. The other lines go away on their own once their cause is fixed (docs/page-upkeep.md, section 8)."
  echo
  # A line kept from the previous report and found again today shows once.
  awk '!seen[$0]++' "$lines"
  if [[ -n $links ]]; then
    echo
    echo "Dead links on the built page:"
    echo
    cat "$links"
  fi
  echo
fi
# The note the next run reads. Kept as it was when main could not be read.
note=${read_now:-$read_before}
if [[ -n $note ]]; then
  echo "$note_start$note -->"
fi
