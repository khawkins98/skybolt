# A grown-up’s guide to the classroom

The classroom offers 180 original questions. Each subject has 30 questions for each year, in ten groups of three. Each group starts with a model and offers related problems so a learner can try the idea again. Every question has three choices, a hint and a short explanation.

## Playing together

Try one question between runs. Start with a comfortable year and let the player choose the next team upgrade. Leave the game paused while you think together.

- **Maths** powers speed. Ask “What are we trying to find?” Draw dots for groups, mark jumps on a line for differences, or sketch a clock. Check an answer by undoing the calculation.
- **English** powers a shield. Ask “Which word gave you the clue?” Read the whole message with the chosen word. For spelling and punctuation, look closely at the written options. Some sound identical.
- **Science** powers a jump. Ask “What do you predict? What evidence would change your mind?” Let the player trace a path, compare observations or say what should stay the same in a test.

When a choice misses, look at the hint or example together. Invite a fresh attempt and read the explanation before heading back to the arena. After the round, ask “What helped you work that out?” A quick guess can be lucky. Explaining a clue and applying it to a new example are better signs of understanding. A learner who solves a problem with a drawing has used a useful strategy.

If you want to follow progress, jot down the topic and what helped. Distinguish an independent answer, a self-chosen strategy, a prompted answer and a correction that needs another try. Return to tricky ideas on another day. Revisit an earlier year if a new idea feels too big.

## Scope

The year labels use England’s lower key stage 2 as a guide. The bank samples curriculum topics for short practice. It cannot cover a whole programme of study or assess independent writing, extended reading and practical investigation. Schools may sequence the material differently.

| Subject | Year 3 practice | Year 4 practice |
| --- | --- | --- |
| [Maths](https://www.gov.uk/government/publications/national-curriculum-in-england-mathematics-programmes-of-study/national-curriculum-in-england-mathematics-programmes-of-study) | Equal groups, place value, counting patterns, addition and subtraction, tables, fractions of sets, clocks, money, turns and chart keys | Thousands, rounding, tables, checking totals, equivalent fractions, decimals, units, area and perimeter, coordinates and timetables |
| [English](https://www.gov.uk/government/publications/national-curriculum-in-england-english-programmes-of-study/national-curriculum-in-england-english-programmes-of-study) | Retrieval, sequence, articles, prefixes, homophones, prepositions, conjunctions, vocabulary, speech marks and feelings | Pronouns, suffixes, spelling, possession, opening phrases, speech punctuation, verb forms, headings, context and inference |
| [Science](https://www.gov.uk/government/publications/national-curriculum-in-england-science-programmes-of-study/national-curriculum-in-england-science-programmes-of-study) | Plant parts, flowers and seeds, skeletons, diets, rocks, fossils and soil, light, shadows, magnetism and testing surfaces | Classification, habitats, teeth and digestion, food chains, states of matter, water cycle, sound, pitch and volume, circuits and conductors |

The Department for Education groups English across both years. The split in this game reflects a suggested progression from short, direct clues to choices requiring comparison or inference. Maths and science follow the year-specific strands, with some recall of earlier skills. Science questions include fair comparisons, interpreting measurements and checking claims against evidence.

## Answer key and checks

The [question bank](../src/questions.ts) stores the correct option and explanation with each question. The correct index starts at zero. To list exact answers in plain text, run this from the repository root with Node 22.18 or newer.

```sh
node --input-type=module <<'JS'
import { questions } from './src/questions.ts'
for (const q of questions) {
  console.log(q.id, q.prompt)
  console.log(' →', q.choices[q.correct], '—', q.why)
}
JS
```

The [question checks](../tests/questions.test.ts) verify unique IDs and prompts, practice coverage, option counts, text lengths, answer positions and a separate maths key. Run `node --test tests/questions.test.ts`. After editing an item, reread the prompt with each choice to check there is just one defensible answer, then review the model, hint and explanation. Keep the IDs stable so saved progress still points to the same skills.
