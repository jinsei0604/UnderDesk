# Rebuilding the approved plush sounds

## Awakening scream (v12)

Requires Python + NumPy and FFmpeg built with the Rubber Band filter.

`python tools/plush_audio/build_ghost_scream.py --ffmpeg <ffmpeg> --output <new-output-directory>`

The script writes an audition WAV and metadata to the requested output directory; it never replaces game assets. The output was approved as v12. Keep the approved WAV byte-identical unless a new edit is requested. Source and license: assets_bossmaker/battle/plush/v12/audio/LICENSE.md.

## Awakening scare (v13, 2026-12-07)

Requires Node.js, FFmpeg built with the Rubber Band filter, FluidSynth and the GeneralUser GS v2.0.3 SoundFont.

`node tools/plush_audio/build_scare_audio.mjs --ffmpeg=<ffmpeg> --fluidsynth=<fluidsynth> --soundfont=<GeneralUser-GS.sf2> --out=<new-output-directory>`

Writes the nine scare sounds (scream, stab, heartbeat, ring, three creaks, rip, boom) to the output directory and prints whether each one is byte-identical to assets_bossmaker/battle/plush/v13/audio/. It never writes into the game folder. Keep the approved WAVs unless a new edit is requested. Source and license: assets_bossmaker/battle/plush/v13/audio/LICENSE.md.
