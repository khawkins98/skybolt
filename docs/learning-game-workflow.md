# How we build and test a learning game

Start with one thing a learner should be able to show on a fresh example. Give it a purpose in the game. Then test whether a player can find the activity, use the help, recover from a mistake and return to play with the reward intact.

## Three skills, three questions

| Skill | Question | What to hand on |
| --- | --- | --- |
| `design-learning-missions` | What should the learner notice, do and explain? | A worked example, a likely misconception, a visual clue and a fresh problem to try later. |
| [EL4CTEO Godot skills](https://github.com/EL4CTEO/godot-skills) | Does the game behave as intended? | A playable build, the checks that passed and any untested platforms or inputs. |
| `evaluate-user-journeys` | Can a new player reach the goal and recover without coaching? | First-attempt observations, evidence of any obstacle, its effect on the task and a retest. |

## Run one small teaching cycle

1. **Design the learning.** Choose a skill from the bank. Name a prerequisite, decide what the first picture must show and solve the question independently. Ask someone else to check the choices and diagram for ambiguity. See the [teaching handbook](teaching-methods.md) for worked patterns and sources.
2. **Connect it to play.** Give the player a reason to use the skill. In Skybolt, solving a question helps the whole team. Pause the match, let the learner explore before committing and keep the full reward after a retry. Specify what must survive an interruption.
3. **Build and verify.** Start with `godot-core` to inspect the project and check the installed engine's API. Use `godot-ui`, `godot-input` or `godot-audio` for the relevant interaction. Compile scripts, smoke-test startup and run the project's regression tests. Inspect the exported game on a display and listen to the actual audio. For another engine, substitute its tools here.
4. **Watch a first attempt.** Give a fresh simulated participant only the player brief. Keep the answer, expected route and suspected problems private. Save the first attempt before coaching or editing. If setup fails, record the blocker and which parts went untested.
5. **Diagnose and retest.** Reproduce the problem separately. Fix an incorrect model in the lesson, a lost state in the game or an inaccessible control in the interface. Check the original task and an adjacent recovery path in the delivered build. Use a fresh participant to test discovery again.

**Learning check.** Later, invite the learner to show how the idea works with a different example. For instance, after matching 2/4 to 1/2, ask them to show why 2/6 and 1/3 end at the same place. Record what they point to or say. A successful simulation establishes only what the agent managed to do.

## A Skybolt example · When help hid the lesson

**Teaching goal.** In a Year 3 English question, the player needs to find a location clue in a sentence. A worked example shows how “where” directs attention to a place.

**First attempt.** In a simulated Linux session, a player tried Listen after a wrong choice. A warning covered the worked example and suggested turning on a setting that was already on.

![Earlier build with a voice warning where the worked example had been](playtests/listen-before.jpg)

**Diagnosis and change.** The host lacked a system speech component. The game used the example area for its warning. A new Read together screen let the player move through the prompt, open help and remaining choices at their own pace. Later feedback found the page had too many buttons, so clicking the question, hint or answer now reads it in place.

![Read together displaying the location example with a way back to the puzzle](playtests/read-together.jpg)

**Evidence.** A follow-up check in the packaged Linux game confirmed that the English example was accessible. A separate muted Maths test checked that returning preserved the attempt, omitted the rejected choice and allowed the full reward. These historical screens show the change. The session did not verify spoken output or a child's understanding.

## Turning Halls · Finding a second example

Three simulated players reached daylight in the muted Linux game. One wanted to practise Maths but had to follow an unlabelled route and hope for a Maths door. Another tried to use a moving staircase picture and found it did nothing. A finish alone would have hidden both problems.

We added a subject selector and trails to hidden prizes. Two fresh players tried the maze without a walkthrough. One found the staircase trail and collected a coin. The other chose Maths, picked 2/2 for two shaded quarters, then used the grouping example on the next visit to choose 1/2. They matched 2/6 to 1/3 and 6/8 to 3/4 without opening help. These observations show that the controls and retry path were discoverable. To check a child's understanding, ask them to show why the shaded length stays the same when they join the pieces.

A sixth player collected two sun coins and visited all three subjects. Their screenshots showed the robot hiding a coin and the trail switching subjects after pickup. Check these side trips in both camera views. The prize now floats above the helmet in third person and the trail remembers the original door.

For a regression test, miss one answer, take a detour and return through another door for the same subject. Check that the answer order, any help the player opened and the full reward survive the trip. The retry keeps all choices available. The Skybolt source includes this test in `godot/tests/halls_test.gd`. Keep the route change quiet. A player should be able to recognise a puzzle they worked out at the end without seeing a list of misses.

### Turning Halls exploration playthroughs

Three simulated players used separate muted Year 3 or Year 4 profiles in the exported Linux game. Each began in the lobby with a goal and no route instructions. All three reached daylight in five puzzle doors. These are observations from screen-based simulations. Test comfort, reading effort and learning with a child separately.

| Goal | What happened | Change to check on replay |
| --- | --- | --- |
| Collect and trade | Found three chests, bought a charm, sold a gem and completed the set. The avatar obscured the trader and a chest. Pressing E early started a Maths puzzle en route. | Frame the target beside the avatar. Keep the chosen trail active past other doors. M restores doors. |
| Fight and escape | Defeated both enemies. A long guided walk felt slow. Resuming the trail in sight of a door briefly led away from it. | Speed up long clear stretches and skip the tile centre when the player has already passed it. Preserve time to react to enemies. |
| Explore backwards | Found Echo, opened a wall with the clock riddle and took two charms outside. Both Maths visits asked for the same product with reversed factors and 20 in the same slot. | Mix fresh topics after independent success. Vary positions within each subject across intervening doors. Keep pending choices, supported retries and scheduled reviews intact. |

On future passes, try a wrong riddle choice and leave, return to the same keeper, and check that the hint and progress remain. Watch a player approach a chest in both views and press E early. After trading, compare the unspent coins, leftover gem value and puzzle rewards against the final bank.

## A reusable playtest sheet

**For the organiser.** Record the build and platform, lesson ID, input method, audio availability and starting state. Use a disposable save and inspect the first screen. Define success and what must stay intact. For a first attempt, use a fresh participant and a separate application profile. For a resumption test, deliberately restore the earlier state.

**For the simulated player.** Copy only this paragraph into a fresh session. Replace the details to suit the mission.

> You are new to this game. Start in the lobby with the supplied test profile. Help your team earn a shield through an English puzzle. Find help if you get stuck, then return to the game. Use only the visible game, keyboard and mouse. Record what you expected, what you tried and what changed, including wrong turns. Stop when you reach the goal or after two unsuccessful attempts to get past the same obstacle.

**For the reviewer.** Keep one record per finding. Record any assistance and distinguish a first attempt, a coached retry, a scripted check and a real learner observation.

| Record | What to capture |
| --- | --- |
| Goal and setup | Which player, task, starting point, build and test conditions? |
| First attempt | What happened before any intervention? Which screen or clip shows it? |
| Impact | Did the player lose a clue, progress, time or the chance to try again? |
| Reproduction | What reproduced the problem? What remains uncertain? |
| Change and retest | What changed, who retried it and what survived leaving and returning? |
| Learning follow-up | What fresh example could reveal understanding? What did the learner actually do, if observed? |

### Before sharing a release

- [ ] Check that the diagram, wording and correct answer agree. Try a mistake and a fresh example.
- [ ] Check a cancelled input, a retry, an interruption and a return to play. Confirm the reward is applied once.
- [ ] Test recorded words, individual sounds and prompt narration separately. Check replay, mute and a device without system speech. Log any missing channel.
- [ ] Keep a link to the evidence and name the device or behaviour still untested. Keep learner details out of portable packs.

**Skybolt audio coverage.** The desktop game and portable bank have 198 AI-recorded prompts, 21 spoken words and six sound-out cues. Six tile puzzles let players compare words. Three other spelling puzzles play the correct word. The earlier browser game includes all 180 of its prompts. Only the games offer an optional device voice for extra help. The game announcements and maze guide clips are separate. For the recording details, see `docs/audio.md` in the Skybolt source.
