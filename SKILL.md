---
name: likeable
description: Build a static website in BAS World branding from a prompt and publish it to GitLab, ready for AWS Amplify. Use when the user asks likeable to build a site, page or small web app, or says "push", "publish" or "deploy" for a site built in this session. Creates a GitLab project in the group labs9802509/projects and pushes the site to it. A shared pipeline then deploys the site and gives a live URL.
---

# likeable

## Build

Keep the site compatible with AWS Amplify static hosting:

- Write the site into its own new directory, for example `./<project-name>/`.
- Use plain static files only: `index.html` at the directory root, with CSS, JavaScript and images beside it.
- Do not add a build step, a package manager or a server. Amplify serves the files as they are.
- Show the user how to open `index.html` locally, and change the site until the user is satisfied.

## Branding

Give every site the BAS World brand, unless the user asks for another style. Source: BAS World Brandbook version 5.0 (January 2026), https://brand-guide.basworld.online/.

| Colour | HEX | Use |
|---|---|---|
| Green | `#009E48` | Primary |
| Black | `#1D1D1A` | Primary |
| White | `#FFFFFF` | Primary |
| Yellow | `#FFCC33` | Call to action only |
| Dark green | `#115F37` | Accent |
| Dark grey | `#5E5E5E` | Accent |
| Light grey | `#B6B6B6` | Accent |
| Orange, red, blue | `#D87200`, `#CC2942`, `#0068D3` | Warning, error and information messages only |

Use green, black or white as the background of a section:

| Background | Large titles | Body text | Call to action |
|---|---|---|---|
| Green | White and black | Black | Yellow button, black text |
| Black | White and green | White | Yellow button, black text |
| White | Black and green | Black | Yellow button, black text |

- **Typeface:** Titillium Web (two letters "l") from Google Fonts, with `sans-serif` as the fallback. Weight 900 in uppercase for the one large title of the page, 600 for subtitles, 400 for body text, italic for quotes.
- **Corners:** rounded corners must be clearly visible. The brandbook gives no value: use a radius between 8 px and 12 px.
- **Logo:** do not draw, imitate or change the BAS World logo. Use a logo file only when the user supplies one, and show no logo without a file.
- **Tone:** open and honest, simple and to the point, factual, and personal. Speak directly to the reader.
- **Words:** in text for customers, write "locations", not "depots", with the name: "BAS World Veghel", "BAS World Spain".

## Push

Run this only when the user says "push", "publish" or "deploy".

1. Choose a project name: lowercase letters, digits and hyphens, 46 characters at most. The name becomes the address `https://<project-name>.labs.basworld.com`. Ask the user if no name is obvious.
2. Run `bash "<this skill directory>/push.sh" <site-dir> <project-name>` with a timeout of 10 minutes. The script waits for the deploy pipeline.
3. Give the user the `project` and `live` links that the script prints, and each `also` and `note` line.

Every project must use the pipeline template https://gitlab.com/labs9802509/pipeline-template. The script adds a `.gitlab-ci.yml` that includes the template when the site has none. Do not write another CI configuration. The script also adds `amplify.yml` when the file is absent.

A later change stays local until the user asks for a push again. Then run the same command: it commits and pushes the change. A site has two addresses. The first deploy gives an `amplifyapp.com` link at once, and the pipeline starts to set up `https://<project-name>.labs.basworld.com`, which needs some minutes. A `note` line says that the address is not ready, or why the site gets none. When the address works, the script prints it as the `live` link and the `amplifyapp.com` link as `also`. Both addresses stay the same for the same project name.

When the user asks for the live link of a site that is already pushed, or whether the `labs.basworld.com` address works yet, run the same command. With no new change it only reports the links.

## If the script stops

- No GitLab token: on macOS the script reads the token from the keychain. When the keychain has none, the script opens a dialog with hidden input and stores the answer in the keychain, so tell the user to expect that dialog. If the user cancels it, run the script again when the user is ready. On another system, the user exports `LIKEABLE_GITLAB_TOKEN` in the shell that starts Claude Code. Never write the token into a file, and never ask the user to paste it into the chat.
- GitLab rejected the token: give the user the `security delete-generic-password` command from the message. The next run asks for a new token.
- The project already exists with content: ask the user for another name.
- The pipeline failed or did not start: the push itself succeeded. Give the user the pipeline link from the message. When the user says that the cause is fixed, run the same command again: with no new change it starts one new pipeline for the same commit and prints the links. Do not start a pipeline in the GitLab web page.
- Files look like secrets: tell the user which files. Remove a file, rename it or edit out the key or token only when the user agrees.
