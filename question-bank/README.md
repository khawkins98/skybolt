# Visual question bank

Unzip the pack and open **index.html** in a browser. It works offline. Choose a year, subject, topic and upper challenge level. Select a tile to hear the word, advance a model to explore it or open the teaching notes to see the answer and a follow-up. **Save selection** writes a smaller JSON bank. Keep the two asset folders alongside that file. Nothing connects to a learner account.

The standalone **Question-library.html** has the same viewer with the pictures and audio embedded. The ZIP is the version to use when building a game. The teaching guide is called **teaching-methods.md**. In the Skybolt source tree it is under **docs/**.

## Connect another game

Read **bank.json** as UTF-8. Any language can use it. The optional JavaScript helpers have no dependencies. For example, save this as **practice.mjs** next to **bank.json** and run `node practice.mjs`.

```js
import { readFileSync } from 'node:fs'
import { select } from './select.mjs'
import { validate } from './validate.mjs'

const bank = JSON.parse(readFileSync(new URL('./bank.json', import.meta.url), 'utf8'))
validate(bank)
const round = select(bank, { year: 4, skill: 'fractions.equivalence', maxLevel: 2 })
for (const topic of round.topics) {
  for (const item of topic.items) {
    console.log(item.id, item.prompt, item.boards?.[0]?.image ?? '(source model)', item.choices)
  }
}
```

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
| Item `boards` | In a built pack each frame has a relative WebP `image` and optional WAV `audio`. Display frame 0 on entry. The pictures are 620 × 350. Keep their aspect ratio. |

**Model steps.** The current frame's `action` labels a button. Pressing it advances one frame. After the last frame, wrap to zero. Several questions deliberately share a starting diagram.

**Sound tiles.** For these six items frame 0 is the target picture with a gap. Frame `1 + originalChoiceIndex` shows the attempted word and plays its audio. Let the player compare it with the target on frame 0 before pressing Check. A preview is free. There are 21 whole-word recordings in the release. Individual phonemes are not recorded. For the other three spelling items only the correct spelling has a recording.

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

For a tile item supply the gap and three preview images in answer order. Use `audio` on every frame, with the target on frame zero. The current spelling format accepts lowercase English words and filenames such as `words/ship.wav`. Keep the audio and word in sync. The validator checks structure, IDs and filenames. Check spelling, audio quality and visual accuracy separately.

In the Skybolt repository the same structure lives in **question-bank/bank.json**. The first 198 board sequences are built from Godot at export time. To add a bank-only item there, supply its own `boards` and corresponding **question-bank/boards/** and **question-bank/words/** files. The bank builder includes it without changing either game's release list. Rebuilding the complete pack from the game repository requires Godot. Editing an extracted pack does not.
