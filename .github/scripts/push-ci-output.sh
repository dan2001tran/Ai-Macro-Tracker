#!/usr/bin/env bash
# Commits files a CI run generated (app screenshots, the walkthrough video) and pushes them to
# the branch that ran. Used by ios.yml and walkthrough.yml.
#
#   TRIGGER_PATHS="<pathspec>..." push-ci-output.sh "<commit message>" <path>...
#
# TRIGGER_PATHS lists the calling workflow's own push paths. The branch can move while a run is
# going: someone pushes new code, or the other workflow pushes its own output. On a rejected
# push this fetches the branch and:
#   - if the new commits touch TRIGGER_PATHS, skips with a notice: they started a newer run of
#     the same workflow, which makes fresh output for that code;
#   - otherwise rebases onto them and retries, since no newer run will replace this output;
#   - if the rebase conflicts (another run already wrote the same files), skips with a notice.
set -euo pipefail

message=$1
shift
branch=${GITHUB_REF_NAME:?}
read -r -a trigger_paths <<< "${TRIGGER_PATHS:?set TRIGGER_PATHS to the workflow push paths}"

export GIT_AUTHOR_NAME=github-actions GIT_AUTHOR_EMAIL=github-actions@github.com
export GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL

git add -- "$@"
if git diff --cached --quiet; then
  echo "No changes to commit."
  exit 0
fi
git commit -q -m "$message"

skip() {
  echo "::notice title=CI output not pushed::$1"
  exit 0
}

for attempt in 1 2 3 4 5; do
  git push -q origin "HEAD:$branch" && exit 0
  echo "Push rejected (attempt $attempt); checking what changed on $branch."
  git fetch -q origin "$branch"
  # Files this workflow triggers on that changed on the remote since the commit this run built.
  if ! changed=$(git diff --name-only HEAD~1...FETCH_HEAD -- "${trigger_paths[@]}"); then
    skip "$branch was rewritten during the run; its next run will make fresh output."
  fi
  if [ -n "$changed" ]; then
    skip "$branch has newer changes that start this workflow again ($(echo "$changed" | head -3 | tr '\n' ' ')); that run will make fresh output."
  fi
  git rebase -q FETCH_HEAD || {
    git rebase --abort
    skip "Another run already updated the same files on $branch."
  }
  sleep $((attempt * 2))
done
echo "::error::Could not push CI output to $branch after 5 attempts."
exit 1
