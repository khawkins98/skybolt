# Skybolt audio

The files in `public/audio/` were made for this game using OpenAI Sound. The announcer is a generated VoiceCaster performance. All twelve calls come from one studio-style read. Each was cut in a silent gap, faded at the edges, levelled to approximately −16 LUFS and encoded as mono MP3. These clips can play offline.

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

The original instrumental `music.mp3` combines mallet percussion, syncopated bass, strings and brass at 128 BPM. The 32-bar stereo loop lasts 60 seconds. Its ending rings over the first beat to smooth the join.

All files decode at 48 kHz. A reference mix with speech gain at 0.95 and music at 0.32 leaves room for effects. The exported calls, instrumental, loop seam and reference mix were checked by ear. Decoded sample counts match the edited masters.

## Recorded questions

The desktop game and both portable viewers include 198 offline prompt recordings, about 21 minutes in all. The earlier browser game embeds the 180 prompts it uses. OpenAI Sound generated the voices from timed scripts. The narrator varies across takes. We wrote out fractions, times and units for the spoken version and used “blank” for a missing word. We listened to the takes, split them in silent gaps and levelled and faded each clip. The question files are 32 kHz mono MP3s at 80 kbps.

With voice enabled, each game plays the question once when it opens. The desktop **Hear question** and browser **Question** buttons replay it. In the portable viewers, choose **Hear question** to start and **Stop audio** to interrupt. Leaving a question ends the recording. The recordings never need a speech service or a network connection.

The desktop **Read together** cards include any open clue and the remaining choices. On these extra cards **Read with device voice** requests an English system voice. The browser game has a separate optional reader for clues and choices. Both skip spelling distractors. The portable viewers keep these extras in print.

## Spelling

The 21 mono WAVs in [godot/assets/words](../godot/assets/words/) were generated with OpenAI Sound. Each utterance was split in silence, levelled, faded and checked by ear. The six Sound tiles puzzles each offer three real words. A new selection interrupts the previous playback so the audio matches the letters in the boxes. The other three recordings are the correct spellings of *running*, *stopped* and *admitted*.

The six **Sound it out** MP3s in [godot/assets/blends](../godot/assets/blends/) model *ship*, *hat*, *bug*, *boat*, *light* and *shop*. Each plays three separated sounds followed by the natural word. We edited sounds from a dedicated AI phonics take and from the recorded words, including the short vowel of *ship*. The cues are fixed recordings for these words. They are supplementary practice, and have not been evaluated by a phonics teacher or a child. They are 32 kHz mono at 96 kbps.

## Maintaining the library

The [prompt manifest](../godot/assets/questions/manifest.json) pairs question IDs with the exact displayed wording. The game and pack builders skip a mismatched recording. The release check rejects incomplete sets. The target word determines the sound-out filename, so a change from *ship* to *shop* also changes the recording. Follow the [bank guide](../question-bank/README.md) to replace recordings or extend a portable pack.
