#!/usr/bin/env bash
# Usage: push.sh <site-dir> <project-name>
# Creates or updates a GitLab project in the labs group and pushes an Amplify-compatible static site to it.
set -euo pipefail

usage='usage: push.sh <site-dir> <project-name>'
dir=${1:?$usage}
name=${2:?$usage}
: "${LIKEABLE_GITLAB_TOKEN:?set LIKEABLE_GITLAB_TOKEN to a GitLab token with the api scope}"

group=labs9802509
group_id=125508093
api=https://gitlab.com/api/v4
here=$(cd "$(dirname "$0")" && pwd)
nl=$'\n'

[[ $name =~ ^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$ ]] || {
  echo "project name: use lowercase letters, digits and hyphens only" >&2
  exit 2
}
# Amplify serves index.html from the root of the repository.
[[ -f $dir/index.html ]] || {
  echo "$dir/index.html not found" >&2
  exit 2
}

# The header goes through a file descriptor, so the token does not show in the process list.
gitlab() { curl -sS -H @<(printf 'PRIVATE-TOKEN: %s\n' "$LIKEABLE_GITLAB_TOKEN") "$@"; }

project=$(gitlab -w '\n%{http_code}' "$api/projects/$group%2F$name")
code=${project##*"$nl"}
case $code in
  200)
    # A name that another person already used must not be overwritten.
    if [[ ! -d $dir/.git && $project != *'"empty_repo":true'* ]]; then
      echo "project $group/$name already exists with content: choose another name" >&2
      exit 1
    fi
    ;;
  404)
    gitlab -f -o /dev/null -X POST --data-urlencode "name=$name" \
      -d "namespace_id=$group_id" -d visibility=private "$api/projects"
    ;;
  *)
    echo "GitLab answered HTTP $code for $group/$name" >&2
    exit 1
    ;;
esac

cd "$dir"
[[ -f amplify.yml ]] || cp "$here/amplify.yml" amplify.yml
[[ -d .git ]] || git init -q -b main
git add -A
# Amplify serves every committed file to the internet, so a secret-shaped file stops the push.
secrets=$(git ls-files | grep -Ei '(^|/)(\.env[^/]*|\.npmrc|\.netrc|credentials[^/]*|id_(rsa|dsa|ecdsa|ed25519)[^/]*|[^/]*\.(pem|key|p12|pfx))$' || true)
[[ -z $secrets ]] || {
  printf 'these files look like secrets, remove them before the push:\n%s\n' "$secrets" >&2
  exit 1
}
git diff --cached --quiet || git commit -q -s -m "feat: Publish site from likeable" \
  -m "The likeable skill made this commit from a static site built in Claude."

# The token travels through the environment, so it does not land in .git/config or in argv.
auth=$(printf 'oauth2:%s' "$LIKEABLE_GITLAB_TOKEN" | base64 | tr -d '\n')
GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=http.https://gitlab.com/.extraHeader GIT_CONFIG_VALUE_0="Authorization: Basic $auth" \
  git push -q "https://gitlab.com/$group/$name.git" HEAD:main

echo "project: https://gitlab.com/$group/$name"
