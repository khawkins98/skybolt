# Visual question bank

Unzip the pack and open **index.html** in a browser. Choose a year, subject, topic and upper challenge level. Advance a model to explore it or open the teaching notes to see the answer and a follow-up. The viewer works offline without a learner account.

The standalone **Question-library.html** has the same viewer with the pictures and audio embedded. The ZIP is the version to use when building a game. Read **teaching-methods.md** for teaching strategies and **learning-game-workflow.md** for a worked playtest, a participant brief and a release checklist. Both guides are under **docs/** in the Skybolt source tree.

## Listen and compare

Both viewers play local recordings on request. The bank includes 198 question prompts, 21 whole words and six sound-out cues. The voices were generated with OpenAI Sound. The viewers use no browser or system speech. Choices, hints and teaching notes remain in print.

- **Hear question** plays the prompt. Select **Stop audio** to interrupt it. A new clip replaces the previous one. Changing questions or filters stops playback.
- **Hear target** plays the word to spell. On a Sound tiles question, **Sound it out** plays the three sounds separately, followed by the whole word at natural speed.
- Select a tile to hear the word you made. Use **Hear my word** and **Hear target** to compare them. Try another tile freely. Select **Check word** when ready. Other questions check your choice immediately.

**Save selection** writes a smaller JSON bank with relative paths. Keep the matching files in **boards/**, **words/**, **questions/** and **blends/** beside that JSON file. Include **questions/manifest.json** so edits can be checked against the recorded wording. Get these files from the ZIP even if you used the standalone viewer to choose the questions.

## Connect another game

Start with the extracted **Question-bank.zip**. Its UTF-8 **bank.json** includes the rendered board paths. The authoring copy in the Skybolt repository still needs the board export.

With Node.js 22.18 or later, run `node practice.mjs` in the extracted folder. The [example host](practice.mjs) uses only Node built-ins. It selects Year 4 fractions and Year 3 sound tiles, checks the media files and simulates a first choice after shuffling. Look for *ship* as the first preview even though **sh** is the third authored choice.

In Node, [readPack](read-pack.mjs) loads the exported bank and checks its structure and recorded wording. Pass a file URL to open a saved selection. In a browser, use `validate(bank, { requireBoards: true })` from [validate.mjs](validate.mjs) to check the structure. In any engine, reject unsupported versions and resolve media relative to the JSON file. The [selection helpers](select.mjs) include `mediaPaths(item)`. Use a set of these paths to copy each required file once.

The selection preserves the order of the source and never mutates it. The included items are shared with the source in memory. Give each game its own progress log and shuffle a separate list of choice indices. Preserve the authored indices when checking an answer or loading a preview. Leave rewards, story, retries, controls and saved progress in the host. The pack contains answer keys, so keep it out of competitive client-side scoring systems that need private answers.

## Format 1

| Field | How to use it |
| --- | --- |
| `version`, `locale`, `topics` | Numeric format version, language tag and ordered array of topic groups. |
| Topic `id`, `subject`, `year`, `name` | Stable topic ID and human-readable grouping. Use the numeric English school year for filtering. |
| Topic `skill`, `goal`, `next` | A skill can recur in different topics or years. The goal describes what to look for. The suggested follow-up is for an adult. |
| Topic `bonus` | Optional. The three percentage items are an extension in the Year 4 menu. Selection excludes bonus material by default. |
| Topic `items` | Ordered array. Each question has a stable, globally unique `id`. Do not compute a year or answer from it. |
| Item `level` | Editorial estimate within a year. 1 uses a familiar step, 2 changes the task, 3 asks for further reasoning. |
| Item `prompt`, `choices`, `correct` | Text, three strings and the zero-based index of the correct string. |
| Item `hint`, `example`, `why` | A clue, a nearby worked example and the explanation for the answer. |
| Item `tiles`, `target` | For missing sounds, replace the single underscore with a choice. The target is the complete correct word. Some spelling items have a spoken target without tiles. |
| Item `narration` | Optional prompt recording at `questions/<id>.mp3`. Use the item ID, for example `questions/m3-array-1.mp3`. |
| Item `blend` | Optional cue for a tile item at `blends/<target>.mp3`, for example `blends/ship.mp3`. |
| Item `boards` | In a built pack each frame has a relative WebP `image` and optional WAV `audio`. Display frame 0 on entry. The pictures are 620 × 350. Keep their aspect ratio. |

**Model steps.** The current frame's `action` labels a button. Pressing it advances one frame. After the last frame, wrap to zero. Several questions deliberately share a starting diagram.

**Sound tiles.** For these six items frame 0 is the target picture with a gap. Frame `1 + originalChoiceIndex` shows the attempted word and plays its audio. The `blend` cue always models the target, even after a different tile is selected. Keep it separate from the preview. For the other three spelling items only the correct spelling has a word recording.

**Check for accidental clues.** A spoken target helps a learner match sounds to letters. Spelling it aloud would give away the answer. Say “blank” for a missing word, listen for pauses that reveal missing punctuation and check that spoken fractions and units match the diagram. Try each problem with and without sound.

## Adjust the challenge

Use the optional filters `year`, `subject`, `skill`, `topicId`, `maxLevel` and `includeBonus` together. An empty match returns an empty topic list. Offer a different topic or a wider choice and keep bonus material opt-in. The ceiling includes easier material so a learner can start with a familiar success. No quiz score changes a level automatically.

For a child who can explain **2/4 = 1/2**, try **2/6 = 1/3**, then **6/8 = 3/4**. Later change one variable, such as which fraction is missing. To add a harder year, give new topics and questions fresh IDs, keep the same skill where appropriate, and set the new year and a challenge level. Recheck prompts, answer keys, distractors, hints, models and pronunciation. Render new boards with the same frame contract. Keep previously used IDs intact so history still has meaning. Check the result with `validate` and a human review of the teaching.

The included art and voices illustrate these questions. A few prompts use game characters, equipment or teams. When re-theming, update every dependent clue, image and explanation together. The game-specific Godot drawing code lives in the Skybolt source. The pack supplies the finished steps so a different game can display them without Godot.

## Add a question without a game engine

In a copy of the extracted ZIP, edit **bank.json**. A game reading that file sees changes immediately. The viewer is a snapshot, so run `node rebuild.mjs --standalone` in the same folder to validate the edited bank and regenerate **index.html** and **Question-library.html**. This command uses only Node's built-in modules. Keep a backup of your editable bank and assets. The standalone preview alone cannot regenerate them.

For a new year you can copy a topic and give it a new ID, a new year number, an updated goal, fresh item IDs and a fresh follow-up. Keep `skill` if the skill is still the same. A regular item needs an opening board and at least one further step. For example, an item named `m5-groups-1` could use the following array as its `boards` field. Supply the actual WebP images, ideally 620 × 350 or twice that resolution.

```json
[
  {"image":"boards/m5-groups-1-0.webp", "action":"Show equal groups"},
  {"image":"boards/m5-groups-1-1.webp", "action":"Start again"}
]
```

For a tile item supply the gap and three preview images in answer order. Omit `action` because selecting a tile controls the picture. Use `audio` on every frame, with the target on frame zero. The current spelling format accepts lowercase English words and filenames such as `words/ship.wav`. The validator checks structure, IDs and filenames. Check spelling, audio quality and visual accuracy separately.

When changing a prompt, remove `narration` until its new recording is ready. Remove `blend` if the target changes. The viewer hides the corresponding buttons. Listen to the replacement MP3, restore its relative path and record the exact displayed prompt under the item's ID in **questions/manifest.json**. Rebuilding stops if a narrated item disagrees with that entry. Older packs and new IDs without an entry still work but need a manual wording check. Use recordings you have permission to share and retain any required credits.

## Maintain the Skybolt source

Edit **question-bank/bank.json**. Godot supplies the first 198 board sequences at export time. For a bank-only addition, supply `boards` and any audio fields yourself. Store their files under **question-bank/** using the same relative paths as the ZIP. The bank builder includes the item without changing either game's release list.

For a question with a Godot model, the packager adds the audio fields automatically. Keep the recordings in **godot/assets/**.

1. Save the prompt as `questions/<id>.mp3`. Once checked, set that item's key in `questions/manifest.json` to the exact `prompt` string from the bank, including punctuation. The packager skips a missing file or mismatched entry. After a wording change, replace the recording before updating the entry.
2. Keep any tile cue in `blends/<target>.mp3`. The packager checks for that file independently. Changing the target selects a different cue. Check the target and each preview against `words/<word>.wav`.
3. Run `npm run bank:sync`, then `npm run bank:build` with Godot and a display. Run `npm run bank:test` to check both offline viewers. Review the rebuilt questions by ear as well.
