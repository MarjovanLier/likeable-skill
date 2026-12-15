---
name: likeable
description: Build a static website from a prompt and publish it to GitLab, ready for AWS Amplify. Use when the user asks likeable to build a site, page or small web app, or says "push", "publish" or "deploy" for a site built in this session. Creates a GitLab project in the labs group and pushes the site to it.
---

# likeable

## Build

Keep the site compatible with AWS Amplify static hosting:

- Write the site into its own new directory, for example `./<project-name>/`.
- Use plain static files only: `index.html` at the directory root, with CSS, JavaScript and images beside it.
- Do not add a build step, a package manager or a server. Amplify serves the files as they are.
- Show the user how to open `index.html` locally, and change the site until the user is satisfied.

## Push

Run this only when the user says "push", "publish" or "deploy".

1. Choose a project name: lowercase letters, digits and hyphens. Ask the user if no name is obvious.
2. Run `bash "<this skill directory>/push.sh" <site-dir> <project-name>`.
3. Give the user the `project` link that the script prints.

The script adds `amplify.yml` to the site when the file is absent.

A later change stays local until the user asks for a push again. Then run the same command: it commits and pushes the change.

## If the script stops

- `LIKEABLE_GITLAB_TOKEN` is not set: ask the user to export it in the shell that starts Claude Code, then start Claude Code again. Never write the token into a file.
- The project already exists with content: ask the user for another name.
- Files look like secrets: tell the user which files. Remove a file, rename it or edit out the key or token only when the user agrees.
