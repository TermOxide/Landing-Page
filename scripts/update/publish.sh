#!/usr/bin/env bash
# Turns what scripts/update/collect.ts wrote into pull requests
# (docs/page-upkeep.md, sections 6 and 7):
#
# - src/data/live.json goes to the data PR, branch chore/auto-update/data,
#   merged here once `pnpm astro check` and `pnpm build` pass;
# - src/data/code/ goes to the code PR, branch chore/auto-update/code, which a
#   person merges.
#
# Run by the Page upkeep workflow from a clone of main with its full history,
# after collect.ts, with GH_TOKEN set:
#
#   scripts/update/publish.sh <file holding collect.ts's output>
#
# DRY_RUN=true opens and updates the pull requests but merges nothing.
set -euo pipefail

sources=$1
dry_run=${DRY_RUN:-false}
data_branch=chore/auto-update/data
code_branch=chore/auto-update/code
data_title="chore: update the page data from the framework"
code_title="chore: copy the framework code shown on the page"
run_url="${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-TermOxide/Landing-Page}/actions/runs/${GITHUB_RUN_ID:-local}"

# Keep what collect.ts wrote, then go back to a clean main.
collected=$(mktemp -d)
trap 'rm -rf "$collected"' EXIT
cp src/data/live.json "$collected/live.json"
cp -r src/data/code "$collected/code"
git restore src/data
git clean -fdq -- src/data

open_pr() {
  gh pr list --head "$1" --state open --json number --jq '.[0].number // empty'
}

# Starts the branch from the open PR's branch, or from main when none is open.
switch_to() {
  local branch=$1 pr=$2
  if [[ -n $pr ]]; then
    git fetch -q origin "$branch"
    git switch -q -C "$branch" "origin/$branch"
  else
    git switch -q -C "$branch" origin/main
  fi
}

# The lease protects against a push made since the fetch; it also replaces a
# leftover branch from a closed PR.
push() {
  git push -q --force-with-lease origin "HEAD:refs/heads/$1"
}

### Data PR (section 6)

data_pr=$(open_pr "$data_branch")
if [[ -z $data_pr ]] && git show origin/main:src/data/live.json | cmp -s "$collected/live.json" -; then
  echo "Data: live.json matches main, nothing to do."
else
  switch_to "$data_branch" "$data_pr"

  # main changed live.json since the branch left it: rebase. Conflicts take the
  # branch's side, and the file is overwritten by the new collection below.
  if [[ -n $data_pr ]]; then
    base=$(git merge-base HEAD origin/main)
    if [[ -n $(git log --format=%H "$base..origin/main" -- src/data/live.json) ]]; then
      git rebase -q -X theirs origin/main
    fi
  fi

  cp "$collected/live.json" src/data/live.json
  if ! git diff --quiet -- src/data/live.json; then
    git add src/data/live.json
    git commit -q -m "$data_title"
  fi

  if git diff --quiet origin/main -- src/data/live.json; then
    # Only reachable with a PR open: main already says the same.
    gh pr close "$data_pr" --comment "main already holds this data ([run]($run_url))."
    git push -q origin --delete "$data_branch"
    echo "Data: PR #$data_pr closed, main already holds this data."
  else
    push "$data_branch"
    if [[ -z $data_pr ]]; then
      {
        echo "Opened by the Page upkeep workflow ([run]($run_url)), described in \`docs/page-upkeep.md\`, section 6."
        echo
        echo "The workflow merges this pull request itself once \`pnpm astro check\` and \`pnpm build\` pass."
      } > "$collected/data-body.md"
      gh pr create --base main --head "$data_branch" --title "$data_title" --body-file "$collected/data-body.md"
      data_pr=$(open_pr "$data_branch")
    fi

    failed=
    if ! pnpm astro check; then
      failed="pnpm astro check"
    elif ! pnpm build; then
      failed="pnpm build"
    fi

    if [[ -n $failed ]]; then
      gh pr comment "$data_pr" --body "Not merged: \`$failed\` failed ([run]($run_url)). Fix the cause on main, then run Page upkeep by hand (\`docs/page-upkeep.md\`, section 11)."
      echo "Data: PR #$data_pr left open, $failed failed."
    elif [[ $dry_run == true ]]; then
      echo "Data: PR #$data_pr passes the checks; dry run, not merged."
    else
      # The repository's commits have a subject and no body.
      gh pr merge "$data_pr" --squash --subject "$data_title" --body "" --match-head-commit "$(git rev-parse HEAD)"
      git push -q origin --delete "$data_branch"
      echo "Data: PR #$data_pr merged into main."
    fi
  fi
fi

### Code PR (section 7)

git fetch -q origin main
code_pr=$(open_pr "$code_branch")
switch_to "$code_branch" "$code_pr"
rm -rf src/data/code
cp -r "$collected/code" src/data/code
git add -A src/data/code

if [[ -n $code_pr ]] && git diff --quiet origin/main -- src/data/code &&
  git diff --quiet "$(git merge-base origin/main HEAD)" -- . ':(exclude)src/data/code'; then
  # The copies are back to what main shows and nobody added fixes on the
  # branch: the pull request has nothing left to show.
  gh pr close "$code_pr" --comment "main already holds these copies ([run]($run_url))."
  git push -q origin --delete "$code_branch"
  echo "Code: PR #$code_pr closed, main already holds these copies."
elif git diff --cached --quiet; then
  if [[ -n $code_pr ]]; then
    echo "Code: PR #$code_pr already holds these copies."
  else
    echo "Code: the copies match main, nothing to do."
  fi
else
  git commit -q -m "$code_title"
  # A person may have pushed fixes on an open code PR: only add on top.
  if [[ -n $code_pr ]]; then
    git push -q origin "HEAD:refs/heads/$code_branch"
  else
    push "$code_branch"
  fi
  {
    echo "Copied by the Page upkeep workflow ([run]($run_url)), described in \`docs/page-upkeep.md\`, section 7. It never merges this pull request."
    echo
    cat "$sources"
    echo
    echo "Before merging, check that:"
    echo
    echo "- \`from\`, \`to\` and \`folds\` in \`src/components/sections/WriteThis.astro\` and \`src/components/sections/Input.astro\` still point at the right lines;"
    echo "- the Cloudflare Pages preview of this branch (the \"Cloudflare Pages\" check below) shows the code as expected."
  } > "$collected/code-body.md"
  if [[ -n $code_pr ]]; then
    gh pr edit "$code_pr" --body-file "$collected/code-body.md"
    echo "Code: PR #$code_pr updated."
  else
    gh pr create --base main --head "$code_branch" --title "$code_title" --body-file "$collected/code-body.md"
    echo "Code: PR opened."
  fi
fi
