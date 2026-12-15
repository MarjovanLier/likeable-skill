# likeable

A Claude Code skill that builds a static website from a prompt and publishes it. You describe the site, Claude builds it in BAS World branding, and "push" gives you a live URL on AWS Amplify.

```
prompt -> Claude builds static files -> "push"
   -> push.sh creates a private GitLab project in labs9802509/projects
   -> the pipeline template deploys the site to AWS Amplify
   -> Claude gives you the project link and the live link
```

## Requirements

- Claude Code, `git` and `curl`.
- A GitLab token with the `api` scope that can create projects in the group `labs9802509/projects`.
- macOS for the keychain and the token dialog. On another system, use the environment variable (see "Token").

## Install

likeable is a Claude Code plugin. Install it in a terminal (Claude Code 2.1.275 or later):

```sh
claude plugin install likeable --marketplace https://github.com/MarjovanLier/likeable-skill.git
```

Or install it inside Claude Code:

```
/plugin marketplace add MarjovanLier/likeable-skill
/plugin install likeable@likeable
```

Start a new Claude Code session after the install. The skill then shows as `likeable:likeable`.

A clone into the skills folder works too. Claude Code loads the folder as the plugin `likeable@skills-dir`, and the skill then shows as `likeable`:

```sh
git clone https://github.com/MarjovanLier/likeable-skill ~/.claude/skills/likeable
```

## Token

`push.sh` looks for the GitLab token in this order:

1. The environment variable `LIKEABLE_GITLAB_TOKEN`, when it is set.
2. The macOS keychain item `likeable-gitlab-token`.
3. A macOS dialog with hidden input. The script stores the answer in the keychain after GitLab accepts it.

To store the token before the first push, run this command. It asks for the token with hidden input:

```sh
security add-generic-password -U -a "$USER" -s likeable-gitlab-token -l "likeable GitLab token" -w
```

Do not write the token into a file, and do not paste it into the chat with Claude.

## Use

1. Start Claude Code in an empty folder.
2. Ask for a site, for example: "Use likeable to build a page for an open day at BAS World Veghel".
3. Change the site until it is correct.
4. Say "push". Claude asks for a project name if none is obvious.

A later change stays local until you say "push" again. Before each push, Claude says what changes and that the site is public.

Ask "what is live?" at any time. Claude gives the link and the edits that are not live yet, and publishes nothing.

## What a push does

1. Creates a private project in `labs9802509/projects` when the name is new.
2. Adds two files to the site when they are absent: `.gitlab-ci.yml`, which includes the pipeline template `labs9802509/pipeline-template`, and `amplify.yml`.
3. Commits the site and pushes it to `main`.
4. Waits for the pipeline, 8 minutes at most.
5. Prints the `project` link and the `live` link, with an `also` or a `note` line about the second address (see below).

A project name has lowercase letters, digits and hyphens only, 46 characters at most. Each new name creates a new Amplify app, so use the same name and the same folder for the same site.

A site has two addresses, and both stay the same for the same project name:

- `https://main.<app-id>.amplifyapp.com` works directly after the first deploy.
- `https://<project-name>.labs.basworld.com` is set up by the pipeline template on the first deploy. Amplify needs some minutes for the DNS records and the certificate.

While the second address is not ready, the push prints the first one as `live` and a `note` line. When the second address works, the push prints it as `live` and the first one as `also`.

A push with no new change reports the links again. When the last deploy failed, that push starts one new deploy for the same commit.

`push.sh --status <site-dir> <project-name>` only reads. It prints the links and the files that differ from the live version.

## Safety checks

The live URL is public. The push stops before a commit when one of these is true:

- The project name already holds content and the site folder is not its repository.
- `index.html` is absent from the root of the site, or a `.gitignore` rule excludes it.
- A file has a secret-like name, such as `.env`, a key file or a `credentials` file.
- A file holds a private key, a GitLab token or an AWS access key id.

The name check and the content check know a fixed list of patterns. They do not replace a review of the files that you publish.

## Branding

Sites get the BAS World brand by default: the brand colours, the Titillium Web typeface, a yellow call to action and the brand tone of voice. The values come from the BAS World Brandbook version 5.0 (January 2026), https://brand-guide.basworld.online/. Ask Claude for another style when the site needs one.

The skill does not draw the BAS World logo. Give Claude an official logo file when the site needs a logo.

## Files

| File | Purpose |
|---|---|
| `SKILL.md` | The instructions that Claude follows: build rules, branding, push steps |
| `push.sh` | Creates the project, runs the safety checks, pushes, waits for the live URL |
| `gitlab-ci.yml` | Copied into a site as `.gitlab-ci.yml`: the include of the pipeline template |
| `amplify.yml` | Copied into a site: Amplify build specification for a site with no build step |
| `.claude-plugin/` | The plugin manifest and the marketplace manifest for the plugin install |

## Update and remove

Plugin install:

```sh
claude plugin marketplace update likeable && claude plugin update likeable@likeable   # update
claude plugin uninstall likeable@likeable                                             # remove
```

A plugin update arrives only when the `version` in `.claude-plugin/plugin.json` is higher than the installed one.

Clone install:

```sh
git -C ~/.claude/skills/likeable pull    # update
rm -rf ~/.claude/skills/likeable         # remove
```

Remove the token from the keychain:

```sh
security delete-generic-password -s likeable-gitlab-token
```

## Limits

- The skill builds plain static files only: no build step and no server.
- The GitLab group and the pipeline template are fixed in `push.sh` and `gitlab-ci.yml`.
- The skill does not delete a GitLab project or an Amplify app.
