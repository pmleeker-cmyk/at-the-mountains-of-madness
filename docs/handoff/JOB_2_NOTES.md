# Notes for Job 2: talking freely

Claude copies this into `ANTIGRAVITY_NEXT.md` when Job 1C is merged. Do not start it before then.

Paul wants the dialogue to be as flexible as possible. All of it is written. There is no AI model in the game. Job 2 is still the Faculty Lounge, the Orne Library and the caseboard. These two things join it.

## 1. Questions in any order

- A group may hold up to seven choices. All of them must be readable at 1280x720 with 24 px text, without covering the last line that was spoken. Let the list scroll if it must, and keep the highlighted choice in view.
- A question with `once` leaves the list after it is asked, and the list comes back after the answer. This already works for looking around a room. It must work the same way for a conversation.
- A choice whose `requires` is not met is not shown. Do not show it grayed out, because that would give something away.
- A choice that is there because of a clue gets a small mark in the accent color. The mark does not say which clue.
- The choice that ends the talk is always last.

## 2. Show a clue

- When a group has `talk`, such as `"talk": "armitage"`, add one more choice above the last one: "Show something from the journal." Leave it out if the player has no clues. A group without `talk`, such as those in Scene 6, never has it.
- It opens the clue list. The player picks a clue with mouse, keyboard or gamepad, or goes back without picking one.
- The answer comes from `data/rpg/show_clues.json`. Play its lines in the dialogue panel, then return to the same list of questions.
- Each clue can be shown to each person once in a scene. After that it is dimmed in the list for that person.
- Effects are applied only once in a game, even if the clue is shown again in a later scene.

The words for all of Act I are approved and are in `data/rpg/show_clues.json` now. Do not change them.

### Format of `show_clues.json`

```json
{
 "people": {
  "armitage": {
   "clues": {
    "A1": [
     { "requires": { "has": ["some_flag"] }, "lines": [ { "speaker": "armitage", "type": "says", "text": "..." } ], "effects": [] },
     { "lines": [ { "speaker": "armitage", "type": "says", "text": "..." } ] }
    ]
   },
   "default": [ { "speaker": "armitage", "type": "says", "text": "..." } ]
  }
 }
}
```

- For a clue, use the first entry whose `requires` is met. An entry with no `requires` always matches.
- If the clue is not listed for that person, play one line from `default`. Use them in turn, so that the same one never comes twice in a row.
- Some entries are Dyer deciding not to show something. They are ordinary lines. Play them the same way.

## 3. Scene 1

The new questions for Scene 1 are approved. They are in `docs/handoff/job_2_scene_one_lines.json`, and not in the data yet, because the Job 1 tests press choices by number. In this job, add those lines to Scene 1 in `data/rpg/case_one_first_half.json`. Point the lines in `comes_after` to the first new line. Then change the tests to find a choice by its line ID. The tests must still use real key, mouse and gamepad events.

Two questions with the same `once` value are two ways of asking the same thing. Using one removes both.

## Tests to add

- Ask every question in a list, in two different orders. Then leave.
- A question that needs a clue is missing without it and present with it.
- Show every clue to every person in the data. Nothing is empty, and the talk always returns to the list.
- Seven choices fit on the screen, or scroll, and each can be reached with keyboard and gamepad.
- Save and quit in the middle of a list of questions, then continue. The questions already asked stay gone.
