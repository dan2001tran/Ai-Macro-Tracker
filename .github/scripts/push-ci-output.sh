#!/usr/bin/env bash
# Commits files a CI run generated (app screenshots, the walkthrough video) and pushes them to
# the branch that ran. Used by ios.yml and walkthrough.yml.
#
#   push-ci-output.sh "<commit message>" <path>...
#
# The branch can move while a run is going: someone pushes new code, or the other workflow
# pushes its own output. On a rejected push this fetches the branch and:
#   - if the new commits only touch docs/ (other CI output), rebases onto them and retries;
#   - if they change code, or the rebase conflicts, skips with a notice. The run for the newer
#     push makes fresh output, and these files would describe older code.
set -euo pipefail

message=$1
shift
branch=${GITHUB_REF_NAME:?}

export GIT_AUTHOR_NAME=github-actions GIT_AUTHOR_EMAIL=github-actions@github.com
export GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL

git add -- "$@"
if git diff --cached --quiet; then
  echo "No changes to commit."
  exit 0
fi
git commit -q -m "$message"

skip() {
  echo "::notice title=CI output not pushed::$1 The newer run on $branch will refresh it."
  exit 0
}

for attempt in 1 2 3 4 5; do
  git push -q origin "HEAD:$branch" && exit 0
  echo "Push rejected (attempt $attempt); checking what changed on $branch."
  git fetch -q origin "$branch"
  # Files changed on the remote since the commit this run built, outside docs/.
  changed=$(git diff --name-only HEAD~1...FETCH_HEAD -- . ':(exclude)docs' 2>/dev/null) || changed="(unknown: history diverged)"
  if [ -n "$changed" ]; then
    skip "$branch has newer code ($(echo "$changed" | head -3 | tr '\n' ' '))."
  fi
  git rebase -q FETCH_HEAD || { git rebase --abort; skip "Another run changed the same files on $branch."; }
  sleep $((attempt * 2))
done
echo "::error::Could not push CI output to $branch after 5 attempts."
exit 1
