# Notes from the Northwing: rules for every agent

This is a Godot 4.8 (GDScript) game. The `rpg` branch is turning it into a detective RPG.

## Where to find your job

Antigravity's current job is in `docs/handoff/ANTIGRAVITY_NEXT.md` on the `rpg` branch. Do that job only.

- **READY:** do the job. If its pull request is already open, stop and say so.
- **CHANGES NEEDED:** make the listed changes on the open pull request's branch.
- **WAITING:** stop and say so.

## Who does what

- **Paul** decides. He has given Claude the power to approve story drafts and to merge finished jobs into `rpg`. Anything that goes into `main` still needs Paul.
- **Antigravity** builds the game.
- **Gemini** writes the story in Google Drive.
- **Claude** reviews pull requests and drafts, puts approved story text into `data/rpg/`, and writes the next job.

## Branches

- Start every job from the latest `rpg`. Open the pull request into `rpg`.
- One job, one branch, one pull request. Never merge your own pull request.
- Do not change `main` or `classic-action`. `classic-action` is the saved side-scrolling game.
- Do not create tags or releases.
- If Claude or Paul asks for changes on an open pull request, push them to the same branch.

## The game

- Prof. William Dyer walks, talks, searches, links clues and makes skill checks. There is no regular combat, jumping or climbing.
- Settings: Arkham (the campus and one boarding house) and the Antarctic only.
- Each room has one fixed camera, angled down. Dyer walks left, right, toward the camera and away from it.
- Skills: Occultism, Fieldcraft, Stealth, Mechanics, Composure, each 1 to 5. A check is 2d6 plus the skill, against a difficulty of 7 to 13. Show the odds before the player commits.
- Failure never blocks the story.
- Two clues prove a conclusion. One clue is a lead.
- Trust runs from 0 to 5.
- Tom Halvorsen always joins the expedition. The player picks two more from Pabodie, Wilmarth, Danforth and Mercer.

## Story text

- Load it from `data/rpg/`. Never put story text in code, and never reword, add or cut lines. Report a problem in the pull request instead.
- Nothing may show, describe or hint at how Lake's party died.

## No spoilers for Paul

Paul wants to play the game and be surprised.

- In chat, pull request titles, descriptions and commit messages, never reveal plot events, clue contents, dialogue, choices or outcomes. Say "Scene 2 works from start to finish," not what happens in it.
- Put screenshots that show story text at the end of the pull request, under a heading that says SPOILERS, inside a collapsed `<details>` block.
- Report problems with a story line by its line ID only.

## The look

This must be a visually stunning game. Follow `docs/handoff/VISUAL_STANDARD.md` in every job. A job that works but looks plain is not finished.

## Quality

- Text is EB Garamond for story and Inter for labels. Body text is at least 24 px at 1280x720.
- Show key names from the player's current bindings, for keyboard and gamepad.
- RPG saves are separate from the old saves.
- Tests must use player inputs. They must not set story progress directly.
- Run both suites before you open a pull request:
  - `godot --headless --path . --import --quit`
  - `godot --headless --path . res://tests/test_runner.tscn`
  - `godot --headless --path . res://tests/playthrough_runner.tscn`
- Put 1280x720 screenshots from the Forward+ renderer in the pull request.
