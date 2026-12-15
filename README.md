# likeable

A Claude Code skill that builds a static website from a prompt and publishes it. You describe the site, Claude builds it in BAS World branding, and "push" gives you a live URL on AWS Amplify.

```
prompt -> Claude builds static files -> "push"
   -> push.sh creates a private GitLab project in labs9802509/projects
   -> the pipeline template deploys the site to AWS Amplify
   -> Claude gives you a temporary link (works now) and a permanent link (to share)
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

A later change stays local until you say "push" again.

Ask "what is live?" at any time. Claude gives the link and the edits that are not live yet, and publishes nothing.

## What a push does

1. Creates a private project in `labs9802509/projects` when the name is new.
2. Adds two files to the site when they are absent: `.gitlab-ci.yml`, which includes the pipeline template `labs9802509/pipeline-template`, and `amplify.yml`.
3. Sets the access rule on the project (see "Who can open a site").
4. Commits the site and pushes it to `main`.
5. Waits for the pipeline, 8 minutes at most, and checks that the access rule is active.
6. Prints the `project` link, who can open the site, the `temporary` link and the `permanent` link (see below).

A project name has lowercase letters, digits and hyphens only, 46 characters at most. Each new name creates a new Amplify app, so use the same name and the same folder for the same site.

Claude always gives you two links, and both stay the same for the same project name:

- **Temporary**, `https://main.<app-id>.amplifyapp.com`: works directly after the first deploy. Use it to look at the site at once. It keeps working.
- **Permanent**, `https://<project-name>.labs.basworld.com`: the link to share. After the first deploy, Amplify needs some minutes for the DNS records and the certificate, and Claude says if it is ready.

Do not open the permanent link before it is ready. Your computer then remembers for up to 15 minutes that the address does not exist.

A push with no new change reports the links again. When the last deploy failed or did not restrict the site, that push starts one new deploy for the same commit.

`push.sh --status <site-dir> <project-name>` only reads. It prints the links and the files that differ from the live version.

## Who can open a site

Only visitors from the BAS network can open a site: BAS HQ (`212.78.211.160/27`), the BAS Tower (`81.173.67.198`) and the BAS hosting block at Interstroom (`80.85.128.32/27`). This applies to both links. Everybody else gets a 403 page: home, other locations, and a phone on mobile data.

- The pipeline template puts an AWS firewall in front of the site before it publishes the files.
- `push.sh` sets the GitLab variable `AMPLIFY_ALLOWED_IPS` on the project before each push. A value there wins over the group and the template. If GitLab refuses it, nothing is pushed.
- After the deploy, `push.sh` reads the job log. It reports an error when the firewall is not active with exactly these addresses.
- A site that went online before version 0.6.0 can still be open. Push it again to restrict it.

To change the list, change `allowed_ips` in `push.sh`. New sites get the new list. For an existing site, a person with AWS access must first remove its old firewall, because AWS does not replace it and the next deploy fails. AWS charges about $15 per month for each site with a firewall.

## Safety checks

The push stops before a commit when one of these is true:

- The project name already holds content and the site folder is not its repository.
- `index.html` is absent from the root of the site, or a `.gitignore` rule excludes it.
- The site has a `.gitlab-ci.yml` that is not the standard one, because that could deploy it without the firewall.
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
