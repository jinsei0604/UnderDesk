# Plush awakening scare sounds (v13)

Sounds for the plush boss awakening scare approved on 2026-12-07. See PROVENANCE.json for every file's origin, hash and in-game use.

## scream_high.wav — edited CC0 recording

Source: **Female Scream 1**, AuraVoice / Nocturnal_Vanguard (the same recording as v12/audio/awakening_scream.wav).

- https://opengameart.org/content/female-scream-1
- Original file: https://opengameart.org/sites/default/files/female_scream_1.ogg (kept in tools/plush_audio/female_scream_1.ogg)
- License: CC0 1.0 Universal — https://creativecommons.org/publicdomain/zero/1.0/
- CC0 permits commercial copying, modification, and redistribution. No attribution is required; the game credits it with thanks in licenses/LICENSES.txt.

This is an edit of a human vocal recording: the strongest 0.79 s were pitched up (three Rubber Band layers at 1.32 / 1.86 / 0.66 with shifted formants), slowed to 0.62x, given a 71 Hz amplitude roughness, a short noise onset and short stereo reflections. No film or game extracts are used. It is not represented as an original recording by the game authors. The source author does not endorse this game.

## stab.wav — rendered with GeneralUser GS

An original dissonant chord (strings, brass, orchestra hit and contrabass) written for this game as MIDI and rendered with FluidSynth and the GeneralUser GS v2.0.3 SoundFont by S. Christian Collins. GeneralUser GS License v2.0: "You may use GeneralUser GS without restriction for your own music creation, private or commercial." No attribution is required.

## All other files — synthesized

heartbeat.wav, ring.wav, creak_0.wav, creak_1.wav, creak_2.wav, rip.wav and boom.wav are computed from sine waves, noise from a fixed seed and simple filters. No recordings or third-party sounds are used.

## Rebuilding

`node tools/plush_audio/build_scare_audio.mjs --ffmpeg=<ffmpeg with rubberband> --fluidsynth=<fluidsynth> --soundfont=<GeneralUser-GS.sf2> --out=<new directory>` writes the same files byte-for-byte and reports whether each one matches these game files. It never writes into this folder.
