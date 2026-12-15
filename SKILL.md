---
name: likeable
description: Build a static website from a prompt and publish it to GitLab, ready for AWS Amplify. Use when the user asks likeable to build a site, page or small web app, or says "push", "publish" or "deploy" for a site built in this session. Creates a GitLab project in the labs group and pushes the site to it. A shared pipeline then deploys the site and gives a live URL.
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
2. Run `bash "<this skill directory>/push.sh" <site-dir> <project-name>` with a timeout of 10 minutes. The script waits for the deploy pipeline.
3. Give the user the `project` and `live` links that the script prints.

Every project must use the pipeline template https://gitlab.com/labs9802509/pipeline-template. The script adds a `.gitlab-ci.yml` that includes the template when the site has none. Do not write another CI configuration. The script also adds `amplify.yml` when the file is absent.

A later change stays local until the user asks for a push again. Then run the same command: it commits and pushes the change.

## If the script stops

- `LIKEABLE_GITLAB_TOKEN` is not set: ask the user to export it in the shell that starts Claude Code, then start Claude Code again. Never write the token into a file.
- The project already exists with content: ask the user for another name.
- The pipeline failed or did not start: the push itself succeeded. Give the user the pipeline link from the message, and do not push again without a change.
- Files look like secrets: tell the user which files. Remove a file, rename it or edit out the key or token only when the user agrees.
