#!/usr/bin/env bash
# Combine the 24 fps Godot showcase frames with the game's own announcer and instrumental.
set -euo pipefail
cd "$(dirname "$0")/.."
frames="${SKYBOLT_FRAMES:?Set SKYBOLT_FRAMES to the directory rendered by tests/showcase.gd}"
test -s "$frames/00719.jpg"
mkdir -p build
"${FFMPEG:-ffmpeg}" -loglevel error -y -framerate 24 -i "$frames/%05d.jpg" \
  -i public/audio/music.mp3 -i public/audio/welcome.mp3 -i public/audio/classroom.mp3 \
  -i public/audio/retry.mp3 -i public/audio/speed.mp3 -i public/audio/grab.mp3 -i public/audio/run.mp3 \
  -filter_complex "[1:a]volume=0.29,afade=t=out:st=29:d=1[m];[2:a]adelay=120:all=1[v1];[3:a]adelay=6310:all=1[v2];[4:a]adelay=9770:all=1[v3];[5:a]adelay=12360:all=1[v4];[6:a]adelay=23950:all=1[v5];[7:a]adelay=26500:all=1[v6];[m][v1][v2][v3][v4][v5][v6]amix=inputs=7:normalize=0:duration=first,alimiter=limit=0.95[a]" \
  -map 0:v -map "[a]" -t 30 -c:v libx264 -preset fast -crf 18 -pix_fmt yuv420p \
  -movflags +faststart -c:a aac -b:a 192k build/Skybolt-tour.mp4
