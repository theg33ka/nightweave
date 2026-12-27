# Nightweave reviewed audio

The game now loads only the user-reviewed audio pools listed in [REVIEWED_AUDIO_ASSETS.json](REVIEWED_AUDIO_ASSETS.json), plus pre-existing warning/countdown cues where no review candidate was requested. The manifest contains author, source link, license, preparation notes, additional source links, and exact file SHA-256. All third-party assets are CC0-1.0; some are licensed HQ previews. The original approved generated blunt hit is byte-identical to the reviewed local reference. No rejected candidate is selected by the audio bank.

Rin uses six isolated takes rather than the multi-take audition sequence. Vega has independent charge, firing and beam contact cues. Combat contacts use source and target metadata, with critical and death recorded independently; repeated area ticks and piercing contacts are rate limited. The approved wind and cricket ambience replaces the generated horror beds; the music bus and personal volume are retained, but no unapproved music track is loaded. The approved Mara contact preserves its original transient, then stretches/lowers the tail with progressive low-pass filtering and fade. Historical generation details are retained below for provenance. Obsolete generated release copies were removed; the original local source material and Git history are retained. The approved blunt is preserved byte-for-byte in reviewed/ref_blunt.wav.

# Nightweave 1.5.5 audio assets

The 13 WAVs shipped in version 1.5.5 were generated locally with OpenMOSS-Team/MOSS-SoundEffect-v2.0 using original text prompts, then edited into game-ready files. No third-party recordings or recognizable music were added. Model source: https://huggingface.co/OpenMOSS-Team/MOSS-SoundEffect-v2.0 (model repository license Apache-2.0). The game does not require the model or any of its dependencies.

## Editing and mix

- 48 kHz, 16-bit PCM, mono one-shots, stereo backgrounds. Original generator files remain unmodified.
- A stable digital whistle was measurable near 3.6 kHz and 16 kHz, alongside comb-like tonal artifacts. Removed by safe band-limiting and targeted notches, with conservative RMS/peak levels and short fades. No clipping.
- One-shots trimmed into 0.68–1.45 s useful windows; retain the approved blunt hit character. Quiet background beds have gentle level control and loop-boundary matching.
- The accepted `Rift_02_deep_cavern_stereo.wav` rework of the 100-step rift sample becomes `ambient_rift.wav` (20 s). The other stereo loops preserve original generated textures. Music beds are independent textures, not beat-synchronized stems; transition by crossfade.
- One-shots' sample peaks are below -10 dBFS; background beds below -13 dBFS, RMS roughly -25 to -30 dBFS. These are asset meters, not whole-game loudness certification.

## Generation inputs

| File | Seed | Steps | Prompt |
|---|---:|---:|---|
| `hit_blunt_01.wav` | 11 | 35 | One single tight heavy melee impact, leather against flesh and armor, deep thud and a little metallic clank, very short decay, close-miked dry isolated game sound |
| `hit_blade_01.wav` | 12 | 35 | One isolated sharp fantasy blade slash through the air then solid impact against armor, crisp whoosh and metal strike, short decay, dry Foley |
| `attack_swish_01.wav` | 13 | 35 | One fast light sword swing through empty air, airy crisp swoosh, exactly one isolated transient, short tail, dry close sound |
| `attack_magic_frost.wav` | 14 | 35 | A single ice magic casting impact, frozen shards sparkle and crack, rising breath of cold wind and sharp crystalline burst, isolated dry fantasy game SFX |
| `attack_magic_gravity.wav` | 15 | 35 | Single dark gravity magic cast, low spatial suction rising into a powerful compact resonant implosion, gravel rattles, isolated game sound |
| `hurt_male_01.wav` | 16 | 35 | One brief wordless low male warrior pain grunt, strained breath from impact, no dialogue, no background, dry clean close microphone vocal Foley |
| `hurt_female_01.wav` | 17 | 35 | One brief wordless female adventurer pain gasp and grunt, no dialogue, no background, dry clean close microphone vocal Foley |
| `attack_effort_01.wav` | 18 | 35 | One short determined wordless battle exertion grunt, human adventurer forcefully swings, quick breath, isolated clean voice Foley, no dialogue |
| `enemy_creature_01.wav` | 19 | 35 | One eerie monstrous creature hiss and low growl with a chitin rattle, restrained dark fantasy game enemy vocal, isolated close sound |
| `ambient_dusk_ruins.wav` | 20 | 35 | Continuous quiet spooky ruined stone arena at night, soft wind, distant eerie rustle, faint underground low rumble, occasional subtle insect sounds, no foreground events, consistent dark fantasy environment ambience |
| `ambient_rift.wav` | 21 | 100 | Continuous dark magical rift ambience, low otherworldly airy humming texture, subtle drifting crystalline whispers and distant cavern resonance, steady unobtrusive fantasy environmental sound |
| `music_calm_texture.wav` | 22 | 35 | Original ominous dark fantasy atmospheric instrumental background texture, low bowed strings drone, soft muted percussion pulse at 90 BPM, no prominent lead melody, restrained tension, continuous steady bed |
| `music_combat_texture.wav` | 23 | 35 | Original dark fantasy action instrumental background layer, tense low bowed strings and driving muted ritual drum percussion at 90 BPM, rhythmic energetic battle atmosphere, no prominent lead melody, consistent intensity without a climax |
