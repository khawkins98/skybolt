# A grown-up’s guide to the classroom

The desktop classroom offers 198 questions. In each year there are 36 Maths, 33 English and 30 Science questions in groups of three. The [visual guide](visual-learning.md) explains how the models work and which activities to try together. The original browser game includes the 180 shared questions. Every question has three choices, a hint and a short explanation.

## Playing together

Try one question between runs. Start with a comfortable year and let the player choose the next team upgrade. Leave the game paused while you think together.

- **Maths** powers speed. Ask “What are we trying to find?” Draw dots for groups, mark jumps on a line for differences, or sketch a clock. Check an answer by undoing the calculation.
- **English** powers a shield. Ask “Which word gave you the clue?” Read the whole message with the chosen word. For spelling and punctuation, look closely at the written options. Some sound identical.
- **Science** powers a jump. Ask “What do you predict? What evidence would change your mind?” Let the player trace a path, compare observations or say what should stay the same in a test.

When a choice misses, look at the hint or example together. Invite a fresh attempt and read the explanation before heading back to the arena. After the round, ask “What helped you work that out?” A quick guess can be lucky. Explaining a clue and applying it to a new example are better signs of understanding. A learner who solves a problem with a drawing has used a useful strategy.

If you want to follow progress, jot down the topic and what helped. Distinguish an independent answer, a self-chosen strategy, a prompted answer and a correction that needs another try. Return to tricky ideas on another day. Revisit an earlier year if a new idea feels too big.

## Trying a door together

In [Turning Halls](desktop.md#turning-halls), every checked answer opens a door with a cheerful line, and the maze quietly changes the route. The line varies with the hall and sounds the same for either outcome. Let the player try the picture or hover over choices before selecting one. They can change their choice until they press **Check answer**. There’s no need to point out a detour. The next visit to the same subject and year can bring back the unfinished puzzle with the same choices and any help the player opened. A correct retry earns the full reward. The finish screen counts visits to each subject and names the last topic solved on a retry. To revisit a subject, press **M** until its name appears, then hold **Q** to walk there.

For a spelling door, ask “Which sound is missing?” Listen to the picture and try a tile aloud before checking it. Later, see if the player can find the same sound in a different word. For example, after building *ship*, ask where they hear *sh* in *fish*. Reaching the garden tells you they completed the game. A fresh example tells you more about what they learned.

## Scope

The year labels use England’s lower key stage 2 as a guide. The bank samples curriculum topics for short practice. It cannot cover a whole programme of study or assess independent writing, extended reading and practical investigation. Schools may sequence the material differently.

| Subject | Year 3 practice | Year 4 practice |
| --- | --- | --- |
| [Maths](https://www.gov.uk/government/publications/national-curriculum-in-england-mathematics-programmes-of-study/national-curriculum-in-england-mathematics-programmes-of-study) | Arrays, halving, equal groups, place value, counting patterns, addition and subtraction, tables, fractions of sets, clocks, money, turns and chart keys | Thousands, rounding, tables, checking totals, equivalent fractions, optional percentage grids, decimals, units, area and perimeter, coordinates and timetables |
| [English](https://www.gov.uk/government/publications/national-curriculum-in-england-english-programmes-of-study/national-curriculum-in-england-english-programmes-of-study) | Sound tiles, retrieval, sequence, articles, prefixes, homophones, prepositions, conjunctions, vocabulary, speech marks and feelings | Sound tiles, pronouns, suffixes, spelling, possession, opening phrases, speech punctuation, verb forms, headings, context and inference |
| [Science](https://www.gov.uk/government/publications/national-curriculum-in-england-science-programmes-of-study/national-curriculum-in-england-science-programmes-of-study) | Plant parts, flowers and seeds, skeletons, diets, rocks, fossils and soil, light, shadows, magnetism and testing surfaces | Classification, habitats, teeth and digestion, food chains, states of matter, water cycle, sound, pitch and volume, circuits and conductors |

The Department for Education groups English across both years. The split in this game reflects a suggested progression from short, direct clues to choices requiring comparison or inference. Maths and science follow the year-specific strands, with some recall of earlier skills. Science questions include fair comparisons, interpreting measurements and checking claims against evidence.

## Answer key and checks

The [question bank](../question-bank/bank.json) stores the correct option and explanation with each question. The correct index starts at zero. The [bank guide](../question-bank/README.md) explains how to reuse the questions and pictures, and the [teaching handbook](teaching-methods.md) gives worked examples, sources and follow-up prompts. To list exact answers in plain text, run this from the repository root with Node 22.18 or newer.

```sh
node --input-type=module <<'JS'
import bank from './question-bank/bank.json' with { type: 'json' }
for (const topic of bank.topics) {
  for (const q of topic.items) {
    console.log(q.id, q.prompt)
    console.log(' →', q.target ?? q.choices[q.correct], '—', q.why)
  }
}
JS
```

The [question checks](../tests/questions.test.ts) verify unique IDs and prompts, practice coverage, option counts, text lengths, answer positions and a separate maths key. The [bank checks](../tests/bank.test.ts) cover skill filters, sound tiles and both published editions. Run `npm test`. After editing an item, reread the prompt with each choice to check there is just one defensible answer, then review the model, hint and explanation. Keep the IDs stable so saved progress still points to the same skills.
