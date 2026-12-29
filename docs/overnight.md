# Desktop iteration log

This is a historical record. Follow the [maintenance guide](maintenance.md) for the current setup, tests and packaging instructions.

Skybolt lives in the separate repository at `/home/khawkins/orca/workspaces/lucian-learning/skybolt`. Work here for the native edition. The older browser game and the separate learning workspace are independent. The learning design skill is at `../capture-the-flag/.agents/skills/design-learning-missions/SKILL.md`. The user journey skill is at `~/.agents/skills/evaluate-user-journeys/SKILL.md`.

## Baseline · 29 December 2026

The original browser prototype has a much smaller world. The native Godot game now has 1.6 km between flags, a 3.6 km chase, 8 or 18 seeded districts, third and first person, four-a-side bots and an untimed solo trip on either map. Try world 1248 for the opening castle, village, cliffs, maze and cave. The classroom has 180 questions. The 12 announcer clips are generated voice performances. Reading a puzzle aloud depends on a system voice.

### First simulated journeys

Fresh participants used only the game screen, mouse and keyboard on isolated Linux displays with new saves. No children or family members took part. These are observations of task completion, with no measure of actual enjoyment, confidence or learning.

- A new blue runner started a team game, found V, entered the classroom, switched to Year 4 and deliberately missed the thousands question. A repeated Hint hid the clue. Example helped them reach 4,000. They resumed in first person with 45 seconds of speed, but a zero coin counter looked inconsistent with the earned five coins. The last control label was cut off. Evidence in the initial session is in /tmp/play-01.jpg through play-17.jpg.
- A simulated parent selected the long course, changed world 8914 to 1519 and explored without the chase. They steered around an obstacle, discovered Sapphire Keep, used M to return to Prism Peaks and banked 17 coins. The lobby label left the current mode ambiguous. The first map tile returned them to the district centre, requiring a manual trip back to the opening pads. Evidence is in /tmp/explorer-01.jpg through explorer-25.jpg.
- Fixes keep the hint visible, separate saved and run coins, show XP, fit the pause label and describe Free roam explicitly. District 01 returns to the starting point. Further regression checks found that a subject double-click could submit an answer, M in Pause did nothing, and holding W through the classroom left the runner stopped. The new input handlers cover these transitions and keep jump and dash from carrying over.
- The full simulation tested 12 layouts and three complete matches. World 1248 reached the first flag in 94.5 simulated seconds and Blue won 2–0 after 353.8 seconds. In 8127 the idle player's team lost 1–2. The world 9999 race finished after 213.4 seconds. All 159,050 simulation checks passed. The scratch-profile test passed 940 integration checks including all subjects, rewards, support labels, menu recovery and travel. The earlier browser suite passed all 18 tests.
- Streaming trials kept at most five districts in memory and reproduced the same scenery on return. Software-rendered jump tests cleared three cave lanes. The tour cuts between locations and uses 24 fixed steps per second, with announcer clips and the game soundtrack mixed afterwards. It shows an earlier lobby label and some landmarks before the final polish. This recording does not measure real-time frame rate.

### Packaged playtest and skills

The EL4CTEO helper checked the installed Godot API, project settings, three export presets and template version. Its GDScript checker compiled 17 scripts cleanly. The startup test ran for 120 frames with no errors. Both local SceneTree suites passed through its script runner.

I extracted the Linux release on a private X11 display. Double-clicking Maths left all three answers unselected. A wrong answer followed by Hint kept the clue on screen. Solving the question and resuming in first person with W held moved the player with 45 seconds of Speed and Bank 5. M opened the map from pause. In world 1519, Free roam explicitly described the absence of rivals and zombies. After visiting Sapphire Keep, map tile 01 returned the runner to the opening pads in Prism Peaks. Finishing banked six coins. Restarting the process showed 11 coins, 35 XP and the Year 4 retry in the locker. The restart test revealed a pluralisation error for a single puzzle. The final package includes the corrected labels and a regression check. Reopening the locker in the final Linux executable showed “1 puzzle” and the saved 11 coins. Zombie Run displayed the live chase camera on Prism Peaks.

The game was rendered on Linux using software OpenGL. Archive inspection confirms the desktop processors and packed game files. Windows and macOS have yet to be run on their target systems. No publisher credentials or notarization were used.

## Running checks here

The Codex user skills directory has the 23 EL4CTEO Godot skills v2.1.0 at revision 94f4bc909ae102d491c8e20521fccd480fdff365. Begin with `godot-core`. The engine and templates are 4.8.stable. The skill helper recognises the engine through GODOT_EXE. Project-owned SceneTree suites run via the script command. The optional GdUnit test runner expects a separate framework.

```bash
cd /home/khawkins/orca/workspaces/lucian-learning/skybolt
export GODOT_EXE="$HOME/.local/bin/skybolt-godot"
skills="$HOME/.agents/skills"
(
  cd godot
  export XDG_DATA_HOME="$(mktemp -d /tmp/skybolt-qa-XXXXXX)"
  python3 "$skills/godot-core/scripts/project_inspect.py"
  python3 "$skills/godot-gdscript/scripts/gd_check.py"
  python3 "$skills/godot-core/scripts/run_godot.py" smoke --frames 120
  python3 "$skills/godot-core/scripts/run_godot.py" script tests/journey_test.gd
  python3 "$skills/godot-core/scripts/run_godot.py" script tests/visual_test.gd
  python3 "$skills/godot-core/scripts/run_godot.py" script tests/match_test.gd -- --full
)
npm test
GODOT="$GODOT_EXE" tools/build-native.sh
python3 tools/check-packages.py
```

Use a subshell for the isolated display. The display helper changes XDG_DATA_HOME, which hides export templates until the subshell exits. Use an unused display for each participant. Replace 86 if another test is using it.

```bash
(
  source ~/.local/opt/skybolt/display 86
  if ! xdotool getdisplaygeometry >/dev/null 2>&1; then
    mkdir -p /tmp/sb8
    test -e /tmp/sb8/xkbcomp || ln -s "$HOME/.local/opt/skybolt/x11/usr/bin/xkbcomp" /tmp/sb8/xkbcomp
    ~/.local/opt/skybolt/SkyX :86 -nolisten tcp -screen 0 1440x810x24 -noreset >/tmp/skybolt-x86.log 2>&1 &
    sleep 1
  fi
  export XDG_DATA_HOME="$(mktemp -d /tmp/skybolt-play-XXXXXX)"
  build/linux/Skybolt.x86_64 --display-driver x11 --audio-driver Dummy --resolution 1440x810 --position 0,0
)
```

Use another shell with `source ~/.local/opt/skybolt/display 86` and `xdotool windowfocus "$(xdotool search --name Skybolt | head -1)"`. Capture with `~/.local/opt/skybolt/snap /tmp/trial.jpg` and inspect the image. Software graphics can take a second or more per frame. Use a fresh agent with a goal and visible starting state for a new journey. Record their first attempt before diagnosis. Check fixes in the exported game as well as in tests. No network service is needed.

## Ideas for the next playtests

Try a first hand-off, a race recovery, finding another way around a maze, returning to a supported topic, playing entirely by keyboard and recovering after a distraction. Use actual observations to decide what to improve. Distinguish an assisted retest from a new participant. Consider whether lengthy routes need more opportunities to stop and resume. Check colour cues, camera motion, bot behaviour and the availability of reading support. The family has yet to try this version. Tests on Windows, macOS and real graphics hardware remain valuable.

## Later passes

### 29 December 2026 · Schedule audit at 06:48 CET

The scheduler recorded one attempt for the 02:30 slot. It ended before play because the Skybolt repository was missing in its environment, and the task paused. No overnight playthrough, changes or builds resulted. The previous commit was 2622e9d at 02:08 CET. The schedule remains paused. A future scheduled task needs verified access to this local checkout, game executable and display tools.

### 29 December 2026 · Catch-up work from 06:48 CET

These six checks ran together in the accessible workspace. Three fresh simulated participants operated the packaged Linux build at commit 2622e9d on separate 1280 × 720 X11 displays with disposable profiles. Three more checks drove the Godot simulation directly. No human players or children took part.

| Goal | Evidence and response |
| --- | --- |
| Keyboard-only Zombie Run | The participant reached the race, earned 50 seconds of Super jump and cleared the crates. Down initially focused the locker, and reaching Zombie Run took five presses. One Down now reaches Zombie Run. Classroom starts with Maths focused. Two Right presses reach Science. |
| Reading and retry | The participant solved the Year 3 location question on retry and received the shield and a related question. Listen [covered the example](playtests/listen-before.jpg) and suggested turning on a setting that was already on. The Linux test environment lacked libspeechd.so.2. The new [Read together screen](playtests/read-together.jpg) shows the prompt, open help and remaining choices at the player's pace. Esc restores the question. The locker now says “Recently solved” and “After a retry”. Spoken playback on a machine with voices remains unverified. |
| Interruption | Controls returned to Pause. Classroom's X ignored clicks, and Esc restarted the match before the player was ready. The X shared its target with a lower button. Independent buttons and tracking where the panel opened now keep the [classroom paused](playtests/classroom-paused.jpg) until [the player resumes](playtests/returned-to-pause.jpg). The map honours the same rule. The regression test confirms the clock and a newly earned shield stay frozen. |
| Flag hand-off | On 1248 the simulated Rookie stood still for 25 seconds before running the centre route and jumping every 48 ticks. Pip handed the flag over at 109.40 and 264.08 seconds. The player scored twice, winning 2–1 after 328.20 seconds. The rerun matched. |
| Race recovery | A standard runner on 1248 steered off the edge after gate one, returned at 200 m and finished the full 3.6 km in 210.12 simulated seconds with seven bumps. The rerun matched. |
| Maze approach | On race world 1248 a straight side trip from the centre stopped against hurdles at 7.3 m in Mirror Labyrinth and 2.2 m in Garden Maze. Shifted the hurdle row four metres to clear the crossing. Regression tests now run to both side pads and back in all 13 maze districts on six seeded race courses. |

The Godot 4.8 checker compiled all 17 scripts. The 120-frame startup test, 958 integration checks and 159,102 simulation checks passed. The full suite included three more end-to-end matches. The scripted game times do not represent real player times. Linux software rendering and silent test audio limit conclusions about performance and speech.

Rebuilt Windows x64, universal macOS and Linux x64. All three archives passed the CPU and game-content checks. In the rebuilt Linux executable I confirmed that the open English example was accessible through Read together and that clicking the classroom X returned to Pause. The system speech query still logs a missing synthesiser on this Linux host. The game continues with the visual alternative. Windows and macOS were checked as packages only.


## Question bank and Godot skills review · 29 December 2026

The [EL4CTEO tools](https://github.com/EL4CTEO/godot-skills) proved useful for verifying the installed Godot 4.8 build. The project inspector identified the compatibility renderer. The API lookup confirmed the lossless WebP setting for the picture exporter. The checker compiled 23 scripts and the startup test ran for 120 frames. The core script runner executed the project's SceneTree tests, including 1,048 journey checks and 1,127 headless visual interaction checks. We did not add a separate test framework.

The render checks needed an actual display. Two exports produced the same 457 board files. The bank viewer test opened both the standalone HTML and the extracted ZIP offline in Chromium, decoded the boards, played a word, exported a selection and rebuilt a temporary pack with a sample Year 5 item. That sample exercised the file format only. The supplied content still covers Years 3 and 4, with optional percentages. Neither engine checks nor a completed interaction establish that a child understands a concept. See [visual review findings](visual-learning.md) and the [teaching handbook](teaching-methods.md).
