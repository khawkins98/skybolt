# See it, try it, explain it

See [How to write a question that teaches](teaching-methods.md) for the reusable methods and sources, and the [question bank guide](../question-bank/README.md) for exporting and adapting the activities.

## What the review found

At revision `fdebd42`, the Godot classroom opened **0 of 180** questions with a model of the idea. Every item followed the same route through the quiz renderer. It showed a prompt and three written options. Help added further text. The reader could narrate misspellings alongside the correct form. The colourful world behind the question gave no evidence for solving it.

The review counted a visual when it showed information the player could reason with on the first screen. A reward icon, illustration unrelated to the question, extra spoken text or diagram hidden behind Hint did not qualify. Each original question now has a model or diagram, and the desktop bank adds 18 activities. All **198** open with visual information, including **72 Maths**, **66 English** and **60 Science**. Three of the Maths activities are optional extensions. The older browser game retains its original classroom.

## Try a short session

Press **E**, choose the year and subject, then select **Topics** at the top left. One puzzle between missions is enough. Let the player investigate, explain one change and return to the game. The clock stops for both teams and the full reward survives a retry.

| Activity | Try this | Ask together |
| --- | --- | --- |
| Year 3 Reading & spelling → Spelling • Sounds | Listen to the target. Place **ch**, then **sh**, in front of **i** and **p**. Replay either word. | What changed between *chip* and *ship*? Which two sounds stayed the same? |
| Year 4 Reading & spelling → Spelling • Sounds | Put **ee**, **oo** or **oa** between **b** and **t**. Listen to *beet*, *boot* and *boat*. | Which box changed? Why are there two letters in it? |
| Year 3 Maths topics → Rows and columns | Look at five rows of four. Count the rows in fours. Regroup those dots by column. | How can it be four groups of five as well? Did any dots move away? |
| Year 3 Maths topics → Share in half | Share 12 counters between two players. Check by combining their shares. | Can you give each player the same number? How do you know all 12 are still there? |
| Year 4 Maths topics → Fractions • Same amount | Line up two bars of the same length. Group the quarters in pairs and join the pieces. | Why do 2/4 and 1/2 end at the same place? Can you try 2/6 and 6/8? |
| Year 4 Maths topics → Percentages • Bonus | Split a hundred square into four equal blocks. Compare the shaded squares with a fraction or percentage. | How many squares are in each quarter? How many are in three of them? |
| Year 3 Science topics → Shadows | Predict what happens as the toy moves closer to the lamp. Switch between positions. | Which part moved? Where do the edges of the shadow meet the wall? |

## Why these models

**Sounds and spelling.** [Reading Rockets describes sound boxes](https://www.readingrockets.org/classroom/classroom-strategies/elkonin-boxes) with one space for each phoneme. Our adaptation keeps **sh** in one space in *ship* and **igh** in one space in *light*. Say the sounds together and then blend them. The picture establishes meaning, and the spoken target and printed letters supply the sound and spelling evidence. This is supplementary practice alongside the school's phonics sequence. See the [Department for Education reading framework](https://assets.publishing.service.gov.uk/media/664f600c05e5fe28788fc437/The_reading_framework_.pdf#page=40).

The player can click, drag or press a number to try a real word without committing. **Hear my word** repeats the current attempt. **Sound out picture** plays the target. For example, a player who tries *ch* can listen to *chip*, then compare it with *ship*. **Check** or Enter submits the word. Listen to the three sounds, pointing to one box at a time, then join in with the whole word. The game does not assess pronunciation or generate arbitrary nonwords. Spelling patterns such as *run → running* have a separate activity showing the spelling change. Doubling a letter does not insert a new consonant sound. See the [English spelling appendix](https://assets.publishing.service.gov.uk/media/5a7ccc06ed915d63cc65ce61/English_Appendix_1_-_Spelling.pdf#page=11).

**Number and quantity.** The [NCETM guide to equal groups](https://www.ncetm.org.uk/classroom-resources/primm-202-structures-multiplication-representing-equal-groups/) links arrangement, repeated addition and multiplication. The game places the count beside each row, then lets the learner change the grouping while preserving the total. After two misses, the worked step uses the current numbers. For 5 × 4 it counts to 16 and invites the learner to finish the last row. Ask for the same reasoning on a fresh question before assuming the idea has stuck. For division, distinguish the number of groups from the number in each group. Sharing 12 between two players asks for the size of one share. Packing 12 in groups of three asks how many groups can be made. [NCETM covers both division structures](https://www.ncetm.org.uk/classroom-resources/primm-206-structures-quotitive-and-partitive-division/).

**Fractions.** Connect the picture explicitly to the symbols, as recommended by the [IES elementary maths practice guide, recommendation 3](https://ies.ed.gov/ncee/wwc/Docs/PracticeGuide/WWC-PraxGuide-Elementary-Math-Summary-508c.pdf#page=6). When 2/4 is renamed 1/2, the shaded length stays fixed. Taking half of that shaded amount would leave 1/4 of the original whole. The separate sharing activity practises finding half of a quantity. [England's mathematics curriculum](https://www.gov.uk/government/publications/national-curriculum-in-england-mathematics-programmes-of-study/national-curriculum-in-england-mathematics-programmes-of-study) includes equivalent fractions in lower key stage 2 and introduces percentages in Year 5. The percentage grid is a choice in the Year 4 menu. Mixed practice skips it.

**Other topics.** Story sequences, word parts and reference arrows make relationships visible in English. Science diagrams show a setup and a changed condition or another way to inspect the evidence. When animals are the choices, the pictures and names shuffle together. Either the numbered picture or the matching answer works. These are illustrated models. A grown-up can follow a prediction with an actual observation, for example by moving a toy towards a torch.

## What the checks establish

The [classroom test](../godot/tests/visual_test.gd) exercises every question in a disposable profile. It checks topic access, mouse and keyboard interaction, preview and cancellation, word recordings, correct answers, support history and optional percentage practice. An on-screen run in Godot 4.8 captured 469 images, including all opening boards, further model steps, tile attempts, retries, rewards and menus. All 1,596 checks passed. The 198 opening boards have 192 distinct views. Related questions can share the same starting picture, for example when finding different teeth in the same mouth. Each board changed after the first interaction. The [journey test](../godot/tests/journey_test.gd) checks that the match waits, the player receives the team benefit and saved progress survives restarting.

Review led to changes including a regrouping label that now follows columns, a clearer display for adding tenths, a corrected story clue and varied fraction answers. The three equivalent-fraction examples require different results. A recorded hint or example takes priority over using the extra picture step. The locker describes what support was used. It cannot measure mastery.

The exported Linux game also ran on a private display. Choosing *chip* with the keyboard, dragging **sh** into the gap and pressing Enter earned Shield on the first attempt. Using the model to match 2/4 with 1/2 earned Speed. Restarting preserved both boosts, 10 coins, 40 XP and both support records. The Windows and universal Mac archives passed package inspection. They have not been tested on those operating systems.

These are software checks and simulated reviews. No child took part. On a later visit, try a fresh example before showing the second step. Listen for whether the learner can explain what changed and what stayed fixed. If they can show the idea but struggles to read the prompt, click the question to hear it before increasing difficulty.
