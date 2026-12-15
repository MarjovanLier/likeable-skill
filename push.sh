#!/usr/bin/env bash
# Usage: push.sh [--status] <site-dir> <project-name>
# With --status it only reads: the links, and which local edits are not live yet.
# Without it: creates or updates a GitLab project in the group labs9802509/projects and pushes a static site to it.
# The site includes the pipeline template labs9802509/pipeline-template, which deploys it to AWS Amplify.
set -euo pipefail
# A caller that runs this script with tracing (bash -x) would print the token.
set +x

usage='usage: push.sh [--status] <site-dir> <project-name>'
SECONDS=0
mode=push
if [[ ${1:-} == --status ]]; then
  mode=status
  shift
fi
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

# The only addresses that can open a site: the RIPE blocks of BAS Holding (HQ) and of the BAS hosting at
# Interstroom, and the line of the BAS Tower.
# Keep the order of "LC_ALL=C sort": the pipeline sorts the list, and the log check below compares the text.
allowed_ips='212.78.211.160/27 80.85.128.32/27 81.173.67.198/32'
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
gitlab() { curl -q -sS -m 60 -H @<(printf 'PRIVATE-TOKEN: %s\n' "$token") "$@"; }

pipelines=https://gitlab.com/$group/$name/-/pipelines
# Reads JSON from standard input and prints the first value of the string field $1.
field() { grep -o "\"$1\":\"[^\"]*\"" | head -1 | cut -d'"' -f4; }

# Puts the log of deploy job $1 in $log. The log says who can open the site and if its domain is ready.
log=
read_log() { log=$(gitlab -f "$project_api/jobs/$1/trace" | tr -d '\r' | sed $'s/\x1b\\[[0-9;]*[A-Za-z]//g'); }
# The template prints this line only after the AWS firewall with exactly this list is active.
restricted() { grep -qF "Private: only $allowed_ips can open it" <<<"$log"; }
# DNS over HTTPS: a normal lookup of a name that does not exist yet stays in the DNS cache of this computer
# for 15 minutes, and the user's browser then cannot open the address after it starts to work.
fetch() { curl -q -s -m 10 --doh-url https://1.1.1.1/dns-query "$@" 2>/dev/null; }

# Prints who can open the deployed site and its links, from $log and the GitLab environment.
links() {
  local url= notes page code custom=https://$name.labs.basworld.com
  # GitLab sets the environment URL a moment after the pipeline succeeds.
  for _ in 1 2 3 4 5 6; do
    url=$(gitlab "$project_api/environments?name=production" | field external_url) || true
    [[ -z $url ]] || break
    sleep 2
  done
  if ! restricted && notes=$(grep -o 'Private: only .* can open it' <<<"$log" | head -1 | sed 's/^Private: only //; s/ can open it$//'); then
    # AWS does not replace a firewall, so a push cannot change this: the deploy would fail.
    echo "access:    only from another list ($notes), not from the BAS network. A push fails until the old firewall is removed in AWS"
  elif ! restricted; then
    echo "access:    NOT RESTRICTED by its last deploy, other people can possibly open it. Push again to restrict it to the BAS network"
  elif code=$(fetch -o /dev/null -w '%{http_code}' "$url/") && [[ $code == 403 ]]; then
    echo "access:    only from the BAS network ($allowed_ips). This computer is on another network, so it gets a block page"
  else
    echo "access:    only from the BAS network ($allowed_ips)"
  fi
  if [[ $url == "$custom" ]]; then
    # The template reports the custom address only when Amplify gave it to this app.
    url=$(grep -o 'Also at: https://[^ ]*' <<<"$log" | head -1 | cut -d' ' -f3) || true
    echo "temporary: ${url:-not reported, see $pipelines}"
    echo "permanent: $custom (works now)"
    return
  fi
  echo "temporary: ${url:-not reported, see $pipelines}"
  # Amplify needs some minutes to set the custom address up, and the environment URL changes only on a later
  # deploy, so the script tests the address itself. The same project name in another group can own the
  # domain, so the address counts only when it serves the same page as this site's Amplify address.
  page=$(fetch -f "$custom/" | cksum) || page=
  if [[ -n $url && -n $page && $page == "$(fetch -f "$url/" | cksum)" ]]; then
    echo "permanent: $custom (works now)"
  elif notes=$(grep -o 'WARNING: .*' <<<"$log"); then
    echo "permanent: none. $notes"
  elif grep -q 'Custom domain .* is being set up' <<<"$log"; then
    # On another network the firewall answers for both addresses. That the new one answers shows that it is ready.
    if [[ ${code:-} == 403 && $(fetch -o /dev/null -w '%{http_code}' "$custom/") == 403 ]]; then
      echo "permanent: $custom (works now)"
      return
    fi
    echo "permanent: $custom (NOT READY, do not open it yet: check again in some minutes)"
  else
    echo "permanent: none yet, the next push with a change sets up $custom"
  fi
}

project=$(gitlab -w '\n%{http_code}' "$project_api")
code=${project##*"$nl"}
case $code in
  200)
    # A name that another person already used must not be overwritten.
    if [[ $mode == push && ! -d $dir/.git && $project != *'"empty_repo":true'* ]]; then
      echo "project $group/$name already exists with content: choose another name" >&2
      exit 1
    fi
    ;;
  404)
    if [[ $mode == status ]]; then
      echo "links:     none, not published yet, the project name is free"
      exit 0
    fi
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
if [[ $mode == status ]]; then
  echo "project:  https://gitlab.com/$group/$name"
  # Keeps git from a refresh of the index: this mode writes nothing.
  export GIT_OPTIONAL_LOCKS=0
  # A failed request stops the script here, so it is never read as "nothing is live".
  deployment=$(gitlab -f "$project_api/deployments?environment=production&status=success&order_by=id&sort=desc&per_page=1")
  live=$(field sha <<<"$deployment") || true
  answer=$(gitlab -f "$project_api/pipelines?ref=main&per_page=1")
  last=$(field status <<<"$answer") || true
  if [[ -n $live ]]; then
    read_log "$(grep -o '"deployable":{"id":[0-9]*' <<<"$deployment" | cut -d: -f3)"
    links
  else
    echo "links:     none, nothing is deployed yet"
  fi
  [[ $last == success ]] || echo "note:     the last deploy is ${last:-missing}: $pipelines"
  if [[ -z $live ]]; then
    exit 0
  elif [[ ! -d .git ]] || ! git cat-file -e "$live^{commit}" 2>/dev/null; then
    echo "edits:    unknown, this folder does not hold the version that is live"
    exit 0
  fi
  changed=$(git diff --name-status --no-renames "$live")
  new=$(git ls-files --others --exclude-standard)
  [[ -z $new ]] || changed+=${changed:+$nl}$(sed $'s/^/A\t/' <<<"$new")
  if [[ -n $changed ]]; then
    echo "edits:    not live yet (A added, M changed, D deleted):"
    sed 's/^/  /' <<<"$changed"
  else
    echo "edits:    none, this folder is the version that is live"
  fi
  exit 0
fi

[[ -f amplify.yml ]] || cp "$here/amplify.yml" amplify.yml
[[ -f .gitlab-ci.yml ]] || cp "$here/gitlab-ci.yml" .gitlab-ci.yml
[[ -d .git ]] || git init -q -b main
git add -A
# Another CI configuration can deploy the site without the firewall of the template.
git show :.gitlab-ci.yml | cmp -s - "$here/gitlab-ci.yml" || {
  echo "this site has its own .gitlab-ci.yml, so access cannot be restricted: delete that file and push again" >&2
  exit 1
}
# Amplify serves every committed file, so a secret-shaped file stops the push.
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

# The template reads this variable for its firewall. A value on the project wins over the group and the template,
# so a change there cannot make this site public. Without it nothing is pushed.
setting=$project_api/variables
rule=(--data-urlencode "value=$allowed_ips" --data-urlencode 'environment_scope=*' -d variable_type=env_var -d protected=false)
code=$(gitlab -o /dev/null -w '%{http_code}' -X PUT "${rule[@]}" "$setting/AMPLIFY_ALLOWED_IPS") || true
if [[ $code == 404 ]]; then
  code=$(gitlab -o /dev/null -w '%{http_code}' -X POST -d key=AMPLIFY_ALLOWED_IPS "${rule[@]}" "$setting") || true
fi
# A second value for one environment would win over this one, so exactly one value must exist, for all environments.
found=$(gitlab -f "$setting?per_page=100" | tr '}' '\n' | grep -F '"key":"AMPLIFY_ALLOWED_IPS"') || true
[[ ($code == 200 || $code == 201) && $found != *"$nl"* && $found == *"\"value\":\"$allowed_ips\""* &&
  $found == *'"environment_scope":"*"'* && $found == *'"variable_type":"env_var"'* ]] || {
  echo "the access restriction is not set correctly on the project (HTTP $code): nothing was pushed" >&2
  echo "check AMPLIFY_ALLOWED_IPS in https://gitlab.com/$group/$name/-/settings/ci_cd" >&2
  exit 1
}

# The token travels through the environment, so it does not land in .git/config or in argv.
# This command holds the credential, so it runs no hooks.
auth=$(printf 'oauth2:%s' "$token" | base64 | tr -d '\n')
pushed=$(GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=http.https://gitlab.com/.extraHeader GIT_CONFIG_VALUE_0="Authorization: Basic $auth" \
  git -c core.hooksPath=/dev/null push --porcelain "https://gitlab.com/$group/$name.git" HEAD:main)
# "=" marks a branch that was already up to date: this run brought no new commit.
retry=
if grep -q '^=' <<<"$pushed"; then retry=1; fi

echo "project:  https://gitlab.com/$group/$name"
poll=$project_api/pipelines?sha=$(git rev-parse HEAD)
status=
none=0
finished=
# A run with no new commit can start one new pipeline for the same commit. It is then followed by its id.
start_again() {
  id=$(gitlab -f -X POST "$project_api/pipeline?ref=main" | grep -o '"id":[0-9]*' | head -1 | cut -d: -f2)
  poll=$project_api/pipelines/$id
  retry=
}
# shortcut: waits 8 minutes at most, because the agent stops the script after 10. Raise both if deploys get slower.
while ((SECONDS < 480)); do
  # An answer that did not arrive says nothing about the pipeline: ask again.
  if ! answer=$(gitlab -f "$poll"); then
    sleep 5
    continue
  fi
  status=$(field status <<<"$answer") || true
  case $status in
    success)
      id=$(grep -o '"id":[0-9]*' <<<"$answer" | head -1 | cut -d: -f2)
      if ! job=$(gitlab -f "$project_api/pipelines/$id/jobs" | grep -o '"id":[0-9]*' | head -1 | cut -d: -f2) || ! read_log "$job"; then
        : # The log did not arrive: ask again.
      elif restricted; then
        finished=1
        break
      elif [[ -n $retry ]]; then
        # The site went online before the firewall existed: deploy it again, now behind the firewall.
        start_again
      else
        echo "the site is online, but the deploy did NOT restrict it to the BAS network: $pipelines" >&2
        exit 1
      fi
      ;;
    failed | canceled | skipped | '')
      # GitLab creates a pipeline in seconds, so an empty list can be too early to count.
      if [[ -z $status ]] && ((++none < 6)); then
        :
      elif [[ -n $retry ]]; then
        start_again
      elif [[ -n $status ]]; then
        echo "pipeline $status: $pipelines" >&2
        exit 1
      else
        echo "pushed, but no pipeline started: $pipelines" >&2
        exit 1
      fi
      ;;
  esac
  sleep 5
done
[[ -n $finished ]] || {
  echo "pushed, but the deploy did not finish in 8 minutes: ask for the link later with --status, or see $pipelines" >&2
  exit 1
}
links
