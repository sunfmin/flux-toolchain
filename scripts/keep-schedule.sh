#!/bin/sh
# Keeps .github/workflows/daily.yml's schedule on. GitHub turns off a public
# repo's schedule after 60 days with no commit; factorium's promotions push
# main whenever work lands, and for a stretch with none, factorium's [idle]
# runs this each day: it turns the workflow back on when it is not active.
# Nothing here writes a branch. Needs gh, logged in, run inside this repo.
set -eu
state=$(gh api 'repos/{owner}/{repo}/actions/workflows/daily.yml' --jq .state)
if [ "$state" = active ]; then
    echo "keep-schedule: daily.yml is active"
    exit 0
fi
echo "keep-schedule: daily.yml is $state: enabling it"
gh workflow enable daily.yml
