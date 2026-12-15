#!/usr/bin/env bash
# Usage: push.sh <site-dir> <project-name>
# Creates or updates a GitLab project in the group labs9802509/projects and pushes a static site to it.
# The site includes the pipeline template labs9802509/pipeline-template, which deploys it to AWS Amplify.
set -euo pipefail
# A caller that runs this script with tracing (bash -x) would print the token.
set +x

usage='usage: push.sh <site-dir> <project-name>'
dir=${1:?$usage}
name=${2:?$usage}
# Child processes must not inherit the token. The first unset drops an export attribute
# that a calling shell can put on these two names.
unset token auth
# Order: an explicit environment variable, then the macOS keychain, then a dialog with hidden input.
# With the keychain, the agent that runs this script does not need the token in its own environment.
token=${LIKEABLE_GITLAB_TOKEN:-$(security find-generic-password -s likeable-gitlab-token -w 2>/dev/null || true)}
unset LIKEABLE_GITLAB_TOKEN
asked=
if [[ -z $token ]]; then
  # The agent's shell has no terminal to read from, so the question is a dialog.
  token=$(osascript -e 'text returned of (display dialog "Paste the GitLab token for likeable. It goes into your macOS keychain." default answer "" with hidden answer with title "likeable")' 2>/dev/null || true)
  asked=1
fi
[[ -n $token ]] || {
  echo "no GitLab token: the dialog gave none. Without macOS, set LIKEABLE_GITLAB_TOKEN" >&2
  exit 2
}
# An exported CDPATH can send a relative cd to a different directory.
unset CDPATH

group=labs9802509/projects
group_id=150495817
api=https://gitlab.com/api/v4
# The API takes the project path as one URL-encoded segment.
project_api=$api/projects/${group//\//%2F}%2F$name
here=$(cd "$(dirname "$0")" && pwd)
nl=$'\n'

# 46 characters at most: the pipeline template serves the site at <name>.labs.basworld.com,
# and it gives no custom domain to a domain name above 64 characters.
[[ $name =~ ^[a-z0-9]([a-z0-9-]{0,44}[a-z0-9])?$ ]] || {
  echo "project name: use lowercase letters, digits and hyphens only, 46 characters at most" >&2
  exit 2
}
# Amplify serves index.html from the root of the repository.
[[ -f $dir/index.html ]] || {
  echo "$dir/index.html not found" >&2
  exit 2
}

# The header goes through a file descriptor, so the token does not show in the process list.
# -q skips ~/.curlrc, where a verbose setting would print the header.
gitlab() { curl -q -sS -H @<(printf 'PRIVATE-TOKEN: %s\n' "$token") "$@"; }

project=$(gitlab -w '\n%{http_code}' "$project_api")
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
  401)
    echo "GitLab rejected the token. Remove a stored one with: security delete-generic-password -s likeable-gitlab-token" >&2
    exit 1
    ;;
  *)
    echo "GitLab answered HTTP $code for $group/$name" >&2
    exit 1
    ;;
esac

# A token from the dialog is stored only now, after GitLab accepted it. Standard input keeps it out of argv.
if [[ -n $asked && $token =~ ^[A-Za-z0-9_.-]+$ ]]; then
  printf 'add-generic-password -U -a %s -s likeable-gitlab-token -w %s\n' "${USER:-likeable}" "$token" | security -i >/dev/null ||
    echo "the token was not stored in the keychain: the dialog returns on the next run" >&2
fi

cd "$dir"
[[ -f amplify.yml ]] || cp "$here/amplify.yml" amplify.yml
[[ -f .gitlab-ci.yml ]] || cp "$here/gitlab-ci.yml" .gitlab-ci.yml
[[ -d .git ]] || git init -q -b main
git add -A
# Amplify serves every committed file to the internet, so a secret-shaped file stops the push.
# grep status 1 means no match. Any other failure stops the script, so a broken scan cannot pass a secret.
# The exit is explicit because the macOS system bash 3.2 does not apply set -e to a failed [[ ]].
scan_failed() {
  echo "the secret scan did not run: nothing was pushed" >&2
  exit 1
}
# LC_ALL=C: in a UTF-8 locale the macOS regex library skips a line that holds an invalid byte.
# -z gives raw paths: the default output quotes non-ASCII names, and a quoted name passes the pattern.
files=$(git ls-files -z | tr '\0' '\n')
secrets=$(LC_ALL=C grep -Ei '(^|/)(\.env[^/]*|[^/]*\.env|\.npmrc|\.netrc|\.htpasswd|credentials[^/]*|id_(rsa|dsa|ecdsa|ed25519)|[^/]*\.(pem|key|p12|pfx))$|(^|/)\.(aws|ssh)/' <<<"$files") || [ $? -eq 1 ] || scan_failed
# A name check misses a key or token inside an ordinary file, such as this token pasted into a script.
leaks=$(LC_ALL=C git grep -laE --cached -e 'PRIVATE KEY-----|glpat-[A-Za-z0-9_.-]{20}|AKIA[0-9A-Z]{16}') || [ $? -eq 1 ] || scan_failed
[[ -z $secrets$leaks ]] || {
  printf 'these files have a secret-like name or hold a key or token, remove or edit them before the push:\n%s\n%s\n' "$secrets" "$leaks" | grep . >&2
  exit 1
}
# A .gitignore rule can keep the entry page out of the commit.
grep -qxF 'index.html' <<<"$files" || {
  echo "index.html is not in the commit: check .gitignore" >&2
  exit 2
}
# No hooks on the commit: a pre-commit hook can stage a file after the scan.
git diff --cached --quiet || git -c core.hooksPath=/dev/null commit -q -s -m "feat: Publish site from likeable" \
  -m "The likeable skill made this commit from a static site built in Claude."

# The token travels through the environment, so it does not land in .git/config or in argv.
# This command holds the credential, so it runs no hooks.
auth=$(printf 'oauth2:%s' "$token" | base64 | tr -d '\n')
pushed=$(GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=http.https://gitlab.com/.extraHeader GIT_CONFIG_VALUE_0="Authorization: Basic $auth" \
  git -c core.hooksPath=/dev/null push --porcelain "https://gitlab.com/$group/$name.git" HEAD:main)
# "=" marks a branch that was already up to date: this run brought no new commit.
retry=
if grep -q '^=' <<<"$pushed"; then retry=1; fi

echo "project:  https://gitlab.com/$group/$name"
pipelines=https://gitlab.com/$group/$name/-/pipelines
poll=$project_api/pipelines?sha=$(git rev-parse HEAD)
status=
# shortcut: waits 10 minutes at most for the deploy pipeline, raise the count if a deploy takes longer.
for i in $(seq 120); do
  status=$(gitlab "$poll" | grep -o '"status":"[a-z_]*"' | head -1 | cut -d'"' -f4) || true
  case $status in
    success) break ;;
    failed | canceled | skipped | '')
      if [[ -n $retry ]]; then
        # A run with no new commit is a second try: start one new pipeline for the same commit,
        # and follow that pipeline by its id.
        id=$(gitlab -f -X POST "$project_api/pipeline?ref=main" | grep -o '"id":[0-9]*' | head -1 | cut -d: -f2)
        poll=$project_api/pipelines/$id
        retry=
      elif [[ -n $status ]]; then
        echo "pipeline $status: $pipelines" >&2
        exit 1
      elif ((i >= 6)); then
        # GitLab creates a pipeline in seconds, so no pipeline after 30 seconds means no CI configuration.
        echo "pushed, but no pipeline started: $pipelines" >&2
        exit 1
      fi
      ;;
  esac
  sleep 5
done
[[ $status == success ]] || {
  echo "pipeline did not finish in 10 minutes: $pipelines" >&2
  exit 1
}
# GitLab sets the environment URL a moment after the pipeline succeeds.
url=
for _ in 1 2 3 4 5 6; do
  url=$(gitlab "$project_api/environments?name=production" | grep -o '"external_url":"[^"]*"' | cut -d'"' -f4) || true
  [[ -z $url ]] || break
  sleep 2
done

# The template also serves the site at <name>.labs.basworld.com. Amplify needs some minutes to set that
# domain up, and the environment URL changes only on a later deploy, so the script tests the address itself.
# The deploy job log says when the domain is not ready or was refused.
pid=$(gitlab "$poll" | grep -o '"id":[0-9]*' | head -1 | cut -d: -f2) || true
jid=$(gitlab "$project_api/pipelines/$pid/jobs" | grep -o '"id":[0-9]*' | head -1 | cut -d: -f2) || true
notes=$(gitlab "$project_api/jobs/$jid/trace" | tr -d '\r' | sed $'s/\x1b\\[[0-9;]*[A-Za-z]//g' |
  grep -oE '(WARNING: .*|Custom domain .* is being set up)') || true
custom=https://$name.labs.basworld.com
# The same project name in another group can own the domain, so the address counts only
# when it serves this site's own index.html.
if curl -q -sf -m 10 "$custom/" 2>/dev/null | cmp -s - index.html; then
  echo "live:     $custom"
  [[ -z $url ]] || echo "also:     $url"
else
  echo "live:     ${url:-not reported, see $pipelines}"
  [[ -z $notes ]] || sed 's/^/note:     /' <<<"$notes"
fi
