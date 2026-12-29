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

## Desktop spelling

The 21 mono WAVs in [godot/assets/words](../godot/assets/words/) were generated with OpenAI Sound using the announcer voice. Each utterance was split in silence, levelled, faded at its boundaries and checked by ear. The six tile puzzles each offer three real words. A new selection interrupts the previous playback so the audio matches the letters in the boxes. The other three recordings are the correct spellings of running, stopped and admitted. Incorrect variants never go to the speech engine. The clips play whole words. Isolated letter sounds are not recorded.

The separate Listen action uses an available English system voice for questions, clues and suitable choices. It expands fractional notation before speaking. The built-in word clips work without system speech. Voice and mute settings apply to both.
