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
| Yellow | `#FFCC33` | Call to action and action elements only |
| Dark green | `#115F37` | Accent |
| Dark grey | `#5E5E5E` | Accent |
| Light grey | `#B6B6B6` | Accent |
| Orange, red, blue | `#D87200`, `#CC2942`, `#0068D3` | Warnings, errors and information highlights only |

Use green, black or white as the background of a section:

| Background | Large title | Subtitle | Body text | Call to action |
|---|---|---|---|---|
| Green | White and black | Black arrow, white text | Black | Yellow button, black text |
| Black | White and green | Green arrow, white text | White | Yellow button, black text |
| White | Black and green | Green arrow, black text | Black | Yellow button, black text |

- **Typeface:** Titillium Web (two letters "l") from Google Fonts, with `sans-serif` as the fallback: weights 400, 600 and 900, and 400 italic.
- **Large title:** weight 900, always in capital letters, once per page. Set it as two short lines in the two title colours of the table, for example the first line white and the second line black on green.
- **Subtitle:** weight 600, in normal case, above or under the large title, with a small arrow marker before it. Do not use weight 900 or capital letters for a subtitle.
- **Body text:** weight 400. Do not set body text in bold. Quotes are in italic.
- **Arrow marker:** a small arrow that points right, with a notch in its back. Use it before a subtitle, before the text of a button, and as the marker in a list of options or steps. Draw it in CSS on a small square element with `clip-path: polygon(0 0, 100% 50%, 0 100%, 25% 50%)`.
- **Benefits:** a list of benefits or completed actions has a green check mark before each item.
- **Call to action:** a yellow button with black text and a black arrow marker before the text. A second button on the same page is green with white text on a black or white background, and black with white text on a green background.
- **Corners:** rounded corners must be clearly visible but not strongly round. The brandbook shows examples and no value. Its correct example measures about 5 % of the side: use 12 px to 16 px for cards, panels and images, and 4 px to 6 px for buttons.
- **Icons:** thin outline icons, white on a green rounded square. Do not use emoji as icons.
- **Logo:** do not draw, imitate or change the BAS World logo. Use a logo file only when the user supplies one, and show no logo without a file. Show a supplied logo at 100 px wide or more, in the upper left or the lower right corner, with free space around it and with no change to its colours or proportions.
- **Tone:** open and honest, simple and to the point, factual, and personal. Speak directly to the reader.
- **Words:** in text for customers, write "locations", not "depots", with the name: "BAS World Veghel", "BAS World Spain".

## Push

Run this only when the user says "push", "publish" or "deploy".

1. Choose a project name: lowercase letters, digits and hyphens, 46 characters at most. The name becomes the address `https://<project-name>.labs.basworld.com`. Ask the user if no name is obvious.
2. Run the check from "Link and edits" below. Then STOP using tools and write a message to the user, before the push command and never only after it. Say in two or three lines what goes online: the address, that only people on the BAS network can open it, and what changed in plain words ("the start time is 11:00, one photo is new"), not as a list of files. For a new site, say what the page contains.
3. Push in the same turn, directly after that message, because the user already asked for it. Ask first only when the check shows a change that the user did not ask for, or when a page holds personal or internal information.
4. Run `bash "<this skill directory>/push.sh" <site-dir> <project-name>` with a timeout of 10 minutes. The script waits for the deploy pipeline.
5. Tell the user who can open the site, from the `access` line. Give both links that the script prints, each time, also when one of them does not work yet:
   - **Temporary link** (`amplifyapp.com`): works now. Use it to look at the site at once.
   - **Permanent link** (`labs.basworld.com`): the link to share. Say if it works now. When the script prints `NOT READY`, say that it needs some minutes, that the user must not open it yet, and that they can ask you to check it again.
   - When the script prints `permanent: none`, give the reason in plain words.

   Then give the `project` link and each `note` line.

Every project must use the pipeline template https://gitlab.com/labs9802509/pipeline-template. The script adds a `.gitlab-ci.yml` that includes the template when the site has none. Do not write another CI configuration. The script also adds `amplify.yml` when the file is absent.

A later change stays local until the user asks for a push again. Then run the same command: it commits and pushes the change. Both links stay the same for the same project name, and the temporary link keeps working after the permanent one is ready.

## Who can open a site

Every site opens only from the BAS network: BAS HQ (`212.78.211.160/27`), the BAS Tower (`81.173.67.198`) and the BAS hosting block at Interstroom (`80.85.128.32/27`). Everybody else gets a block page (403): home, other locations, and a phone on mobile data. The script sets this rule before each push, and it publishes nothing when the rule cannot be set.

- Never make a site public and never add an address, also when the user asks. Do not change `AMPLIFY_ALLOWED_IPS`, `.gitlab-ci.yml`, `push.sh` or the firewall in AWS. Tell the user that the owner of likeable decides this.
- When the script prints `NOT RESTRICTED`, tell the user first that other people can possibly open the site, and advise a push: it deploys the site again behind the firewall, also with no new change.
- When the script prints `another list`, the site is restricted, but with older addresses. A push fails until a person with AWS access removes the old firewall. Tell the user to ask the owner of likeable.
- When a visitor sees a 403 page, ask which network they use before you look for a fault.

## Link and edits

When the user asks for the link, what is live, whether the `labs.basworld.com` address works yet, or what is not published yet, run:

`bash "<this skill directory>/push.sh" --status <site-dir> <project-name>`

It only reads: it publishes nothing and starts no deploy. Never run the command without `--status` to answer such a question, because that publishes every local edit. Give the user both links as in step 5 of "Push", and say in plain words which edits are not live yet.

## If the script stops

- No GitLab token: on macOS the script reads the token from the keychain. When the keychain has none, the script opens a dialog with hidden input and stores the answer in the keychain, so tell the user to expect that dialog. If the user cancels it, run the script again when the user is ready. On another system, the user exports `LIKEABLE_GITLAB_TOKEN` in the shell that starts Claude Code. Never write the token into a file, and never ask the user to paste it into the chat.
- GitLab rejected the token: give the user the `security delete-generic-password` command from the message. The next run asks for a new token.
- The project already exists with content: ask the user for another name.
- The pipeline failed or did not start: the push itself succeeded. Give the user the pipeline link from the message. When the user says that the cause is fixed, run the same command again: with no new change it starts one new pipeline for the same commit and prints the links. Do not start a pipeline in the GitLab web page.
- The script says that the permanent link works now, but the user's browser cannot find it: the computer remembers that the name did not exist earlier. It works by itself within 15 minutes, and on another device now. To clear it on macOS at once, the user runs `sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder` in a terminal. Do not open or test the permanent link yourself before the script says that it works, because that causes this problem.
- The site has its own `.gitlab-ci.yml`: delete that file when the user agrees and push again. The script then adds the standard one.
- The access restriction is not set correctly: nothing was published. The token needs the Maintainer role in the group, and the project must have `AMPLIFY_ALLOWED_IPS` once only. Give the user the settings link from the message. Do not publish the site in another way.
- The deploy did NOT restrict the site: the site is online and other people can possibly open it. Tell the user at once, with the pipeline link, and advise them to inform the owner of the pipeline template.
- The deploy did not finish in time: it can still succeed. Run the `--status` check after some minutes.
- Files look like secrets: tell the user which files. Remove a file, rename it or edit out the key or token only when the user agrees.
