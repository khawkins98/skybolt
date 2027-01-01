# Skybolt audio

The files in `public/audio/` were made for this game. The first twelve announcer calls share one OpenAI Sound recording. The nine lines marked Chatterbox use an open speech model matched to the announcer. The two Turning Halls lines share a separate OpenAI Sound take with a Welsh English guide. Each clip was cut in a silent gap, faded at the edges, levelled to approximately −16 LUFS and encoded as mono MP3. These clips can play offline.

| File | Seconds | Spoken line |
|---|---:|---|
| welcome.mp3 | 3.04 | Welcome to Skybolt! Ready, Blue Team? |
| flag.mp3 | 5.26 | Grab the red flag and bring it back to blue base. First team to two wins! |
| run.mp3 | 3.40 | Zombie Run! Race through the gates to the finish! |
| grab.mp3 | 2.46 | Flag secured! Back to blue base! |
| score.mp3 | 2.43 | Nice delivery! One more to go! |
| checkpoint.mp3 | 0.93 | Checkpoint! |
| classroom.mp3 | 3.39 | Classroom time! Pick a boost for your team. |
| retry.mp3 | 2.57 | Take your time. Try the hint. |
| speed.mp3 | 1.97 | Speed boost! Go, go, go! |
| shield.mp3 | 0.96 | Shields up! |
| jump.mp3 | 2.33 | Super jump! Reach for the clouds! |
| victory.mp3 | 2.01 | Great finish, Blue Team! |
| good_job.mp3 | 1.43 | Good job! You got it! *(Chatterbox)* |
| awesome.mp3 | 1.86 | Awesome work! Keep going! *(Chatterbox)* |
| try_again.mp3 | 1.86 | Nice try! Give it another go! *(Chatterbox)* |
| iron_armor.mp3 | 0.98 | Iron armor! *(Chatterbox)* |
| gold_armor.mp3 | 1.03 | Gold armor! *(Chatterbox)* |
| diamond_armor.mp3 | 0.89 | Diamond armor! *(Chatterbox)* |
| netherite_armor.mp3 | 1.21 | Netherite armor! *(Chatterbox)* |
| sword.mp3 | 0.74 | Sword ready! *(Chatterbox)* |
| pickaxe.mp3 | 0.83 | Pickaxe ready! *(Chatterbox)* |
| halls.mp3 | 5.75 | Welcome to the Turning Halls! Pick a door and solve its puzzle to find daylight. |
| halls_exit.mp3 | 3.03 | You found daylight! The moths are free! |

The original instrumental `music.mp3` combines mallet percussion, syncopated bass, strings and brass at 128 BPM. The 32-bar stereo loop lasts 60 seconds. Its ending rings over the first beat to smooth the join.

All files decode at 48 kHz. A reference mix with speech gain at 0.95 and music at 0.32 leaves room for effects. The exported calls, instrumental, loop seam and reference mix were checked by ear. Decoded sample counts match the edited masters.

## Recorded questions

The desktop game and both portable viewers include 198 offline prompt recordings, about 21 minutes in all. The earlier browser game embeds the 180 prompts it uses. OpenAI Sound generated the voices from timed scripts. The narrator varies across takes. We wrote out fractions, times and units for the spoken version and used “blank” for a missing word. We listened to the takes, split them in silent gaps and levelled and faded each clip. The question files are 32 kHz mono MP3s at 80 kbps.

With voice enabled, each game plays the question once when it opens. On the desktop, click the question to replay it. The browser game has a **Question** button. In the portable viewers, choose **Hear question** to start and **Stop audio** to interrupt. Leaving a question ends the recording. The recordings never need a speech service or a network connection.

## Recorded help and gameplay

With **Voice** enabled, Godot plays short recordings for door openings, finds, trades, crafting and shop offers. Turning Halls uses the same neutral door lines for either answer. Hovering over an offer reads it before you confirm. **Hint** and **Example** speak as they open. At a boss gate, a voice explains how answers take hearts from the boss and calls out each hit or miss. Listen for the spelling word after the call and a hint after a miss. Moving on stops playback. Other puzzles outside Turning Halls play encouragement followed by the hint after a miss. Hovering over an available choice waits for the current narration to finish, including the spelling word after a question.

The classic browser game plays numbered choices and clues on request. Both games skip spelling distractors and fall back to system speech for unfamiliar lines. Without a suitable voice, the text stays visible. Portable question viewers keep these extras in print.

The [narration index](../godot/narration/index.json) maps exact wording to 32 kHz mono MP3s made with OpenAI Sound. Voices vary between takes. To add or replace a line, listen to the finished clip, especially numbers, units and similar spellings. Save it beside the index. Use the exact text passed to `audio.read` in Godot, including spaces. For lessons, index the displayed wording too when [Journal.speech](../godot/journal.gd) expands a symbol or fraction. For example, `1/2` and `one half` share a recording. The classic build copies only the lesson lines it uses.

Run `npm run bank:sync` and `npm run bank:check` to see which lesson lines need fallback. Run `npm run test:native` to import new clips and check playback. Include the MP3s, their Godot import files and the index together. See [browser development](browser.md#develop) for the offline build and tests.

## Spelling

The 21 mono WAVs in [godot/assets/words](../godot/assets/words/) were generated with OpenAI Sound. Each utterance was split in silence, levelled, faded and checked by ear. The six Sound tiles puzzles each offer three real words. A new selection interrupts the previous playback so the audio matches the letters in the boxes. The other three recordings are the correct spellings of *running*, *stopped* and *admitted*.

The six **Sound out picture** MP3s, played by clicking the picture on the desktop, are in [godot/assets/blends](../godot/assets/blends/). They model *ship*, *hat*, *bug*, *boat*, *light* and *shop*. Each plays three separated sounds followed by the natural word. We edited sounds from a dedicated AI phonics take and from the recorded words, including the short vowel of *ship*. The cues are fixed recordings for these words. They are supplementary practice, and have not been evaluated by a phonics teacher or a child. They are 32 kHz mono at 96 kbps.

## Making voices and SFX

The original twelve announcer calls and 198 question recordings were made with OpenAI Sound (and vary slightly across takes). The praise, retry and gear lines come from [Chatterbox](https://github.com/resemble-ai/chatterbox), an open speech model with an MIT licence. It runs offline after its first download and needs no API key. Given the announcer's own calls as a reference, it keeps one voice when a gear call follows straight after praise. Chatterbox adds an inaudible watermark that marks the audio as generated.

1. **Render several takes** in a throwaway folder outside the repository, with Python 3.12 and about 8 GB of free disk space. Only use the game's announcer as the reference, never a recording of a real person.
   ```sh
   uv venv --python 3.12 tts && uv pip install --python tts/bin/python chatterbox-tts "setuptools<81" soundfile
   A=/path/to/skybolt/public/audio
   ffmpeg -y -i $A/score.mp3 -i $A/speed.mp3 -i $A/jump.mp3 -i $A/victory.mp3 -i $A/grab.mp3 -i $A/welcome.mp3 \
     -filter_complex "concat=n=6:v=0:a=1,aresample=24000" -ac 1 announcer.wav
   ```
   ```python
   import torch, soundfile as sf
   from chatterbox.tts import ChatterboxTTS

   model = ChatterboxTTS.from_pretrained(device="mps")  # "cuda" or "cpu" elsewhere
   model.prepare_conditionals("announcer.wav", exaggeration=0.7)
   for take, energy in enumerate([0.7, 0.6, 0.85]):
       torch.manual_seed(100 + take)
       audio = model.generate("Good job! You got it!", exaggeration=energy, cfg_weight=0.4, temperature=0.7)
       audio = audio.squeeze(0).cpu().numpy()
       # Loud takes pass full scale, so leave headroom before saving.
       sf.write(f"good_job_{take}.wav", audio * 0.89 / abs(audio).max(), model.sr, subtype="PCM_24")
   ```
   Short lines sometimes come out wrong ("Fine armor" for "Iron armor"), so check the words of every take.
2. **Master the best take** to match existing clips (48 kHz mono MP3, 128 kbps, ~−16 LUFS, trimmed silence, gentle fades):
   ```sh
   ffmpeg -y -i good_job_2.wav -ar 48000 -ac 1 \
     -af "highpass=f=85,silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,afade=t=in:st=0:d=0.03,areverse,acompressor=threshold=-18dB:ratio=2.5:attack=10:release=80,loudnorm=I=-16:TP=-1.5:LRA=9,afade=t=in:st=0:d=0.015" \
     -b:a 128k public/audio/good_job.mp3
   ffprobe -v error -show_entries format=duration -of csv=p=0 public/audio/good_job.mp3
   ```
3. **Verify by ear & sync:** listen to the exported MP3 directly, add it to `clips` in [sound.gd](../godot/sound.gd), run `npm run bank:sync` (mirrors `public/audio/*.mp3` → `godot/assets/audio/`), and record its duration and line in the table above.
4. **Synthesized SFX, chimes & chaining:** [sound.gd](../godot/sound.gd) synthesizes sweep effects (`click`, `star`, `tag`, `dash`, `jumpFX`, `splash`, `bolt`, `shock`, `slash` and `smash`), a plucked `bow` string, a `fireball` whoosh, an Enderman `blink`, a crunchy `eat`, the giant’s `roar` and warm metallic chimes (`chime()`) at runtime for `cloak`, `armor_clad` (also aliased as `forge`), `sword_get`, `pickaxe_get`, `armor_block`, `reward` (C–E–G–C arpeggio) and `retry` (gentle G–E drop), and chains queued clips via `_queue` / `_after_clip()`:
   - Boss answers play a bolt, then a smash or retry chime at impact. The recorded call queues the target word for spelling puzzles, then the hint on a miss.
   - Correct classroom answers play `reward` chime plus `audio.cheer(word, then_clip)` (optional spelling word → alternating `good_job` / `awesome` → optional power or `victory` call).
   - Missed classroom answers play `retry` chime plus `audio.encourage(word, second_miss)` (optional word → `retry` on first miss, `try_again` on repeat misses).

## Tactile UI, footsteps and 3D spatial audio

[sound.gd](../godot/sound.gd) also synthesises subtle, randomised audio cues at runtime (`AudioStreamRandomizer` with `PLAYBACK_RANDOM_NO_REPEATS`, slight pitch and volume jitter) so interface actions and movement stay tactile without sounding repetitive:

- **Interface micro-sounds** (`play_ui()`): `hover` (quiet ~24 ms wooden/glassy tick with a 45 ms debounce, fired on pointer hover and keyboard focus moves in [interface.gd](../godot/interface.gd)), `click` (tactile ~46 ms pop), `toggle` (crisp detent switch for settings, tabs, swatches and outfit picks) and `back` (gentle downward tap on cancel/close/Escape).
- **Surface-textured footsteps** (`surface_at()` and `play_step()`): ten distinct footstep textures across all modes: `step_grass`, `step_stone`, `step_wood` (CTF bridges), `step_sand` (canyon), `step_snow`, `step_crystal` (cave/crystal and crystal/end sky-blocks), `step_nether`, `step_end`, `step_oil` (puddles) and `step_bush` (stealth bushes), plus `step_land` (landing thud), `step_giant` (heavy stomp for Big Zombie and Big Piglin) and `wing_flap` (Ender Dragon wingbeat). Local footsteps work in both third-person and first-person views (`rig.gd`).
- **3D spatial nearby-player audio** (`bind_stage()` and `play_3d()`): a 16-voice `AudioStreamPlayer3D` pool attached to the active `stage` (`inverse distance`, low-pass distance filtering at 4.6 kHz, stereo panning `1.2`) places nearby teammates, rivals, monsters and giant pursuers in 3D space around the active `Camera3D` listener. Nearby footsteps, landings, dashes, jumps, bolts, slashes, smashes, Creeper hisses/booms, shield bumps and bow shots attenuate naturally with distance.

Headless test runs use Godot's Dummy audio driver, so verify loudness and stereo balance by ear in a live desktop launch.

## Maintaining the library

The [prompt manifest](../godot/assets/questions/manifest.json) pairs question IDs with the exact displayed wording. The game and pack builders skip a mismatched recording. The release check rejects incomplete sets. The target word determines the sound-out filename, so a change from *ship* to *shop* also changes the recording. Follow the [bank guide](../question-bank/README.md) to replace recordings or extend a portable pack.
