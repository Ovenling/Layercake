# Bundled sound effects

The presets reproduce the approved listening-probe choices: Whoosh B, the selected Raspberry mouse click,
and keyboard A–C, with A (`clicky`) as the default key press. Assets are embedded
in the executable as stereo 48 kHz
little-endian float PCM. Format conversion does not change levels, channels,
timing or mastering. No downloads or scripting runtime are needed to play them.

Attribution format: `[based on] <FILE> by <USER> - <LINK> - License: CC0`.
The `based on` prefix is used for edited recordings.

## Whoosh

```plaintext
based on Woosh by 1bob - https://freesound.org/s/831936/ - License: CC0
```

- Original: <https://freesound.org/s/831936/>
- Publisher and license: <https://www.remotion.dev/docs/sfx/whoosh>
- Download: <https://remotion.media/whoosh.wav>
- Resampled to stereo 48 kHz and peak-adjusted to 0.5, as heard in Whoosh B.
- 7,370 stereo frames (0.153541667 seconds).
- Approved WAV SHA256: `87989b01289c5ec47c772ba5a66cc1fe77d2da6bd4470fd2698df11a10e2dc0d`
- `whoosh.f32le` SHA256: `a2a77c04b0db8b6bc313403e371a48ee020542a46e2265f817fd80ac11124270`

## Click

```plaintext
based on Raspberry Mouse, Single Click.wav by Joseph SARDIN - https://bigsoundbank.com/raspberry-mouse-single-click-s1735.html - License: CC0
```

- Download: <https://bigsoundbank.com/UPLOAD/bwf-en/1735.wav>
- Resample to stereo 48000 Hz; high-pass 35 Hz and low-pass 15000 Hz; Extract source frames 0–22765 (end exclusive after resampling); preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; retain selected frames 5931–14980, with up to 1 ms lead and 12 ms tail; Fade 0.25 ms in and 6 ms out; peak-adjust to 0.4; Canonicalize signed zero to positive zero.
- 9,049 stereo frames (0.188520833 seconds).
- Source SHA256: `cb4e184417c3b72b8c90cd5f5b5bf8f1f85372a818aff78357f6a0e506ec6b8e`
- `click.f32le` SHA256: `cf23e84e56ec607220fbf19bd8a30aab4520d4ad7f16734fab4c993bde2a3839`

## Key press — clicky (A, default)

```plaintext
based on Single Mechanical Keyboard Tap.wav by Professor-Syntax - https://freesound.org/people/Professor-Syntax/sounds/523768/ - License: CC0
```

- Public preview: <https://cdn.freesound.org/previews/523/523768_11581194-hq.mp3>
- MX Blue switches. Extract 0.078–0.234 seconds, high-pass at 60 Hz,
  0.5 ms attack fade, 6 ms end fade, peak-adjusted to 0.5.
- 7,489 stereo frames (0.156020833 seconds).
- Approved WAV SHA256: `32e759c9dd83e618b97fc3e998150e6646eed17ad6e3402cd9840c202ea5c00b`
- `key_press-clicky.f32le` SHA256: `8c7d1fcfcbd49316c78f3aeb80d2345b2dcb713ef837bc4b36400015449d483d`

## Key press — linear (B)

```plaintext
based on keyboard2.wav by samchitto - https://freesound.org/people/samchitto/sounds/696040/ - License: CC0
```

- Public preview: <https://cdn.freesound.org/previews/696/696040_2439420-hq.mp3>
- Linear mechanical switches. Extract 0.200–0.380 seconds, high-pass at 60 Hz,
  0.5 ms attack fade, 6 ms end fade, peak-adjusted to 0.5.
- 8,640 stereo frames (0.180 seconds).
- Approved WAV SHA256: `a4fa6c6b7a53974e650aef43d679a437e3923976d83a2a276facc03d2af83cdf`
- `key_press-linear.f32le` SHA256: `75e2f689f53872eaf04e6e89e7e1f7e96dac9b81ec14754d737099a20d0b39e4`

## Key press — light (C)

```plaintext
based on keypress-010.wav by unicaegames - https://opengameart.org/content/keyboard-soundpack-1-typing-and-single-keystrokes - License: CC0
```

- Source pack: **Keyboard Soundpack #1 [Typing and Single Keystrokes]**;
  file `Single Keys/keypress-010.wav`.
- Download: <https://opengameart.org/sites/default/files/unicae_games_keyboard_soundpack_1_0.zip>
- Cherry KC 1000. Extract 0.052–0.226 seconds, high-pass at 60 Hz,
  0.5 ms attack fade, 6 ms end fade, peak-adjusted to 0.5.
- 8,352 stereo frames (0.174 seconds).
- Approved WAV SHA256: `9f1b186ad4a4d2a50406d2c0a1f4f885cba3d1b52f701d066e807d5179b44d55`
- `key_press-light.f32le` SHA256: `947a7557e2e377af5e8ccd9742a43b8e5d2e8c46693d939e3f33af88013ced90`

A and B use the creators' public compressed previews; C uses the original WAV.
All three preserve the comparison's edited samples exactly after PCM conversion.

CC0 terms: <https://creativecommons.org/publicdomain/zero/1.0/>

Pop and impact use native procedural samples.

## Extended library

The nineteen additions use CC0 source audio. Hover and glitch are removed;
their historical assets and attribution remain archived. Round 11 rerolls
success, error, warning, tick, unlock and riser. Notification remains exact and
is excluded alongside the eleven earlier approved additions, click and shutter.
New source audio uses public high-quality MP3 previews of CC0 Freesound files.
The entries below record source links, processing and checksums. Playback embeds
mastered stereo 48 kHz float PCM and needs no runtime downloads or processing.

Robin Lamb's approved sparkle uses the CC0 VCSL and VSCO 2 CE libraries from
Versilian Studios, including Sam Gossner and Simon Dalzell, with sample cutting
by Elan Hickler: <https://github.com/sgossner/VCSL> and
<https://github.com/sgossner/VSCO-2-CE>.

### notification

```plaintext
based on Notification Sound 2 by deadrobotmusic - https://freesound.org/people/deadrobotmusic/sounds/750608/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/750/750608_11532701-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 35 Hz and low-pass 5000 Hz; Extract source frames 0–31568 (end exclusive after resampling); preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; retain selected frames 327–18658, with up to 1 ms lead and 12 ms tail; Fade 1 ms in and 12 ms out; peak-adjust to 0.16 for quiet interface playback; Canonicalize signed zero to positive zero.
- 18,331 stereo frames (0.381895833 seconds).
- Source SHA256: `fe2220e492a5f4f4c4574f7b0a52e6166723607c59b7e3af26f8a9a1cfadb789`
- `notification.f32le` SHA256: `40114fa65508cb6be57d778163c348f23f3728b77efd8e7fb7c57d0ba00f0ee5`

### success / confirmation (SfxOptionsRound6 B)

```plaintext
based on GASP_UI_Confirm.wav by Rob_Marion - https://freesound.org/people/Rob_Marion/sounds/542044/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/542/542044_6856600-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 35 Hz and low-pass 5000 Hz; preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; keep resampled frames 0–26904 exclusive, including up to 1 ms lead and 12 ms tail; Fade 1 ms in and 12 ms out; peak-adjust to 0.16, for this audition; Canonicalize signed zero to positive zero.
- 26,904 stereo frames (0.560500000 seconds).
- Source SHA256: `589f8939d3910d1c5216887f853036676eea41ce3d6f24c2f99a4727e92ba449`
- `success.f32le` SHA256: `42d2d379f1ce934be289c4cd806720d1faafb2142dde221fb495f7d57043cbb0`


### success-blip / blip (SfxOptionsRound6 C)

```plaintext
based on Positive Blip Effect by CogFireStudios - https://freesound.org/people/CogFireStudios/sounds/531512/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/531/531512_7614679-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 35 Hz and low-pass 5000 Hz; preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; keep resampled frames 0–117263 exclusive, including up to 1 ms lead and 12 ms tail; Fade 1 ms in and 12 ms out; peak-adjust to 0.16, for this audition; Canonicalize signed zero to positive zero.
- 117,263 stereo frames (2.442979167 seconds).
- Source SHA256: `574db760c6257fc90ad04f67edb1a8f15ea92ab6879415a6a2b7018ca698cbad`
- `success-blip.f32le` SHA256: `71812f3070046a64c650299015ce62627f339e8c247f7bc482488b35e3d4ab28`


### success-piano / piano (SfxOptionsRound6 E)

```plaintext
based on successarpeggio.flac by djm62 - https://freesound.org/people/djm62/sounds/318968/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/318/318968_125955-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 35 Hz and low-pass 5000 Hz; preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; keep resampled frames 0–18251 exclusive, including up to 1 ms lead and 12 ms tail; Fade 1 ms in and 12 ms out; peak-adjust to 0.16, for this audition; Canonicalize signed zero to positive zero.
- 18,251 stereo frames (0.380229167 seconds).
- Source SHA256: `ff57e932416ce61c37a5f1bcfeaf850690c20e2e82666889da258036c8c18ada`
- `success-piano.f32le` SHA256: `8fcb612653641a637d2863c1615242c7f608c740c96fb200b3e2218ec3c00be2`


### error

```plaintext
based on Error by Kastenfrosch - https://freesound.org/people/Kastenfrosch/sounds/521973/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/521/521973_311243-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 35 Hz and low-pass 5000 Hz; Extract source frames 0–96000 (end exclusive after resampling); preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; retain selected frames 0–40713, with up to 1 ms lead and 12 ms tail; Fade 1 ms in and 12 ms out; peak-adjust to 0.14 for quiet interface playback; Canonicalize signed zero to positive zero.
- 40,713 stereo frames (0.848187500 seconds).
- Source SHA256: `b883e85e0ec3c851c0146244bea1d033fea9ba680942557cff3e2cef08b6efe3`
- `error.f32le` SHA256: `c356431f5918cc6a7c4eff60b4be7e0c671a238038110ad3be836de1fb117e9c`

### error / buzz (B)

```plaintext
based on acess denied buzz by Jacco18 - https://freesound.org/people/Jacco18/sounds/419023/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/419/419023_215268-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 35 Hz and low-pass 5000 Hz; preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; keep resampled frames 364–14849 exclusive, including up to 1 ms lead and 12 ms tail; Fade 1 ms in and 12 ms out; peak-adjust to 0.14, matching the current preset peak; Canonicalize signed zero to positive zero.
- 14,485 stereo frames (0.301770833 seconds).
- Source SHA256: `ed1dea858470e787ea608de4b3bd63ce0a6261af62a0ce609b9cbe03e7fe7982`
- `error-buzz.f32le` SHA256: `99e92778322ae56142217dddcbc9217e0d3fff90cb7ef79b35674599430dfcf7`

### warning / chime (B, default)

```plaintext
based on Low-battery.mp3 by oysterqueen - https://freesound.org/people/oysterqueen/sounds/582986/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/582/582986_13153333-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 35 Hz and low-pass 5000 Hz; preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; keep resampled frames 541–59611 exclusive, including up to 1 ms lead and 12 ms tail; Fade 1 ms in and 12 ms out; peak-adjust to 0.14, for restrained playback; Canonicalize signed zero to positive zero; Keep the first half of the approved round 2 master: frames 0–29535 exclusive; Trim outer near-silence at 0.01 of peak; keep approved-master frames 2–25062 exclusive with up to 1 ms lead and 6 ms tail; Fade only new boundaries: 0.25 ms in and 5 ms out; preserve approved pitch, speed, volume and interior samples; Canonicalize signed zero to positive zero.
- 25,060 stereo frames (0.522083333 seconds).
- Source SHA256: `f7192e96124118367a356186e5fc0b87f0a4767e42c63df7043c987234925548`
- `warning.f32le` SHA256: `cbaea821821482e5e09ba6247e44f4750391cf88181048a3cbdcabc8ae95ed39`

### warning / beep (C)

```plaintext
based on Warning sound notification by Froey_ - https://freesound.org/people/Froey_/sounds/818442/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/818/818442_8331855-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 35 Hz and low-pass 5000 Hz; preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; keep resampled frames 1927–61098 exclusive, including up to 1 ms lead and 12 ms tail; Fade 1 ms in and 12 ms out; peak-adjust to 0.14, for restrained playback; Canonicalize signed zero to positive zero; Keep the first third of the approved round 2 master: frames 0–19723 exclusive; Trim outer near-silence at 0.01 of peak; keep approved-master frames 22–17357 exclusive with up to 1 ms lead and 6 ms tail; Fade only new boundaries: 0.25 ms in and 5 ms out; preserve approved pitch, speed, volume and interior samples; Canonicalize signed zero to positive zero.
- 17,335 stereo frames (0.361145833 seconds).
- Source SHA256: `f5fd4a0fb2e2e03fa9735b87262665331c123fe4889391c09db5585a4fbd6948`
- `warning-beep.f32le` SHA256: `5a75fd8f0c4c6da8aff44563774557b7e86c63639cc45819ca99319dbd6ce175`

### toggle

```plaintext
based on click_switch.wav by StarTowerStudio - https://freesound.org/people/StarTowerStudio/sounds/424987/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/424/424987_8533382-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 45 Hz and low-pass 12000 Hz; Extract source frames 0–12261 (end exclusive after resampling); preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; retain selected frames 0–12261, with up to 1 ms lead and 12 ms tail; Fade 0.25 ms in and 6 ms out; peak-adjust to 0.3; Canonicalize signed zero to positive zero; Trim approved round 7 master to frames 4493–9663 (end exclusive); active threshold 0.01 of peak with 1 ms lead and 6 ms tail; remove quiet room-noise padding; Fade only new boundaries: 0.25 ms in and 5 ms out; preserve approved gain, pitch, speed and all interior samples; Canonicalize signed zero to positive zero for sample-exact native mixing.
- 5,170 stereo frames (0.107708333 seconds).
- Source SHA256: `a8434a70076da1147faba2bf792a34d688c2ed1f4a4de88a0ea9d438b0602dec`
- `toggle.f32le` SHA256: `255c19e17f08067de9c1de3a66a4cf0541fbb5be5e7ef27ad382b024b2a1fe76`

### snap

```plaintext
based on 0483.wav by Joseph SARDIN - https://bigsoundbank.com/finger-clashes-s0483.html - License: CC0
```

- Download: <https://bigsoundbank.com/UPLOAD/bwf-en/0483.wav>
- Resample to stereo 48000 Hz; high-pass 35 Hz and low-pass 14000 Hz; Extract source frames 532800–554400 (end exclusive after resampling); preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; retain selected frames 5256–9896, with up to 1 ms lead and 12 ms tail; Fade 1 ms in and 6 ms out; peak-adjust to 0.4; Canonicalize signed zero to positive zero.
- 4,640 stereo frames (0.096666667 seconds).
- Source SHA256: `337c1de855dafb8fbd528675e85393e0bd58d40ae563644934c6fcc251d5a6c5`
- `snap.f32le` SHA256: `2648cb4a373c262576627db78f09abe6735bf42142f75d86155ed18888e6e2f4`

### tick (approved C)

```plaintext
based on wooden button by Troube - https://freesound.org/people/Troube/sounds/686544/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/686/686544_12843138-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 80 Hz and low-pass 7000 Hz; preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; keep resampled frames 2069–6150 exclusive, including up to 1 ms lead and 12 ms tail; Fade 0.25 ms in and 6 ms out; peak-adjust to 0.085, matching the current preset peak; Canonicalize signed zero to positive zero.
- 4,081 stereo frames (0.085020833 seconds).
- Source SHA256: `3b7dc575dfa1e49f4268048493f41a91cd075bd12fd756cf789cf48e64a7fa9f`
- `tick.f32le` SHA256: `62b3fc5ca908aba7c55a2056b3b00183359ee2f5302c2b877f7c7df037df8e22`

### typewriter

```plaintext
based on typewriter7.wav by Cassie-OrbitGames - https://opengameart.org/content/typewriter-sounds - License: CC0
```

- Download: <https://opengameart.org/sites/default/files/typewriter7.wav>
- Resample to stereo 48000 Hz; high-pass 65 Hz and low-pass 7500 Hz; Extract source frames 0–13297 (end exclusive); Trim outer near-silence below 0.003 of peak; retain selected frames 104–13297, with up to 1 ms lead and 12 ms tail; Fade 1 ms in and 6 ms out; peak-adjust to 0.4; Canonicalize signed zero to positive zero.
- 13,193 stereo frames (0.274854167 seconds).
- Source SHA256: `113210a80c394cb3ad0d8b7d773ff752b81cb42bb193efb4d11eb8379f736144`
- `typewriter.f32le` SHA256: `72b4dbeb203f1afdc0a49a6ae7faac7741ab7a436601598d155da2ca2b72b483`

### shutter

```plaintext
based on Triggering camera.wav by DenisChardonnet - https://bigsoundbank.com/triggering-camera-s0307.html - License: CC0
```

- Download: <https://bigsoundbank.com/UPLOAD/bwf-en/0307.wav>
- Resample to stereo 48000 Hz; high-pass 35 Hz and low-pass 15000 Hz; Extract source frames 0–17033 (end exclusive after resampling); preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; retain selected frames 0–17033, with up to 1 ms lead and 12 ms tail; Fade 0.25 ms in and 6 ms out; peak-adjust to 0.4; Canonicalize signed zero to positive zero.
- 17,033 stereo frames (0.354854167 seconds).
- Source SHA256: `c37fb32b58ef3cfe51df841e39a27e1ba83e916054922dd665ff3857012218ca`
- `shutter.f32le` SHA256: `b16d220faa3020587d640327e2efe48f800ea6ad392efd72e2ff511360b25ff7`

### page_turn

```plaintext
based on Page Turn (1) by OwlStorm - https://freesound.org/people/OwlStorm/sounds/151220/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/151/151220_140737-hq.mp3>
- Resample to stereo 48000 Hz; extract source frames 0–28257 (end exclusive); Trim outer near-silence below 0.001 of peak: retain selected frames 0–28257 (end exclusive); Fade 0.5 ms in and 6 ms out; peak-adjust to 0.5; Canonicalize signed zero to positive zero.
- 28,257 stereo frames (0.588687500 seconds).
- Source SHA256: `41f51725007894483999812091faf74d0d341092c0a24c55c0778fe245ea45f4`
- `page_turn.f32le` SHA256: `fb031dd59a7e0e1a2c52182ff5f9878a2f74f19e0c3e281f67bb03db5aa29cd2`

### stamp

```plaintext
based on stamp.aif by queensize - https://freesound.org/people/queensize/sounds/33310/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/33/33310_174164-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 45 Hz and low-pass 12000 Hz; Extract source frames 2880–40800 (end exclusive after resampling); preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; retain selected frames 1369–37920, with up to 1 ms lead and 12 ms tail; Fade 0.25 ms in and 6 ms out; peak-adjust to 0.32; Canonicalize signed zero to positive zero.
- 36,551 stereo frames (0.761479167 seconds).
- Source SHA256: `72567225899465c38c16e924003103851a12320bf3757b4c8f9ebc92ef0b8199`
- `stamp.f32le` SHA256: `9cd977f8b43f9fa11b0a3a6920d66d2e75d229be10ef49912969a273b6bdf6a7`

### lock

```plaintext
based on Engage by SamsterBirdies - https://freesound.org/people/SamsterBirdies/sounds/521053/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/521/521053_5487341-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 45 Hz and low-pass 12000 Hz; Extract source frames 0–19200 (end exclusive after resampling); preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; retain selected frames 76–19200, with up to 1 ms lead and 12 ms tail; Fade 1 ms in and 6 ms out; peak-adjust to 0.29; Canonicalize signed zero to positive zero.
- 19,124 stereo frames (0.398416667 seconds).
- Source SHA256: `c4d993518ed540418d9724b6cc1bca2782fdcf0af358e340fdfe0a99a356a530`
- `lock.f32le` SHA256: `f875246a8d6e75345a7c98f55ddd37457486aec1db280b3a8d95657c817aa36d`

### unlock / tumbler (A, default)

```plaintext
based on unlock.wav by GaussTheWizard - https://freesound.org/people/GaussTheWizard/sounds/706893/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/706/706893_5065048-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 80 Hz and low-pass 7000 Hz; preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; keep resampled frames 30–32197 exclusive, including up to 1 ms lead and 12 ms tail; Fade 1 ms in and 12 ms out; peak-adjust to 0.16, for restrained playback; Canonicalize signed zero to positive zero; Trim outer near-silence at 0.01 of peak; keep approved-master frames 643–28839 exclusive with up to 1 ms lead and 6 ms tail; Fade only new boundaries: 0.25 ms in and 5 ms out; preserve approved pitch, speed, volume and interior samples; Canonicalize signed zero to positive zero.
- 28,196 stereo frames (0.587416667 seconds).
- Source SHA256: `1b2b51b59192ebc41bf41e1b47b3a99b38f2ab810b99030c0c1792817617257d`
- `unlock.f32le` SHA256: `f7a46ebfdc4f3c4b0623229a856894df6fe2d71043c797dfcac492243f26f3b5`

### unlock / padlock (B)

```plaintext
based on Lock 1 - Open Lock 2.wav by SpaceJoe - https://freesound.org/people/SpaceJoe/sounds/342625/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/342/342625_6150892-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 80 Hz and low-pass 7000 Hz; preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; keep resampled frames 5299–45377 exclusive, including up to 1 ms lead and 12 ms tail; Fade 1 ms in and 12 ms out; peak-adjust to 0.16, for restrained playback; Canonicalize signed zero to positive zero; Trim outer near-silence at 0.01 of peak; keep approved-master frames 16000–29460 exclusive with up to 1 ms lead and 6 ms tail; Fade only new boundaries: 0.25 ms in and 5 ms out; preserve approved pitch, speed, volume and interior samples; Canonicalize signed zero to positive zero.
- 13,460 stereo frames (0.280416667 seconds).
- Source SHA256: `4ae376fb8820154be5bda5ce78e45df2fa0d76e10c172b65063fd4bdf13a9be3`
- `unlock-padlock.f32le` SHA256: `e97a59c081c78c69162f5c5ede81c50d1cb88cc9a0a064696ad635475588c810`

### coin

```plaintext
based on Coins #2.wav by Joseph SARDIN - https://bigsoundbank.com/coins-2-s0194.html - License: CC0
```

- Download: <https://bigsoundbank.com/UPLOAD/bwf-en/0194.wav>
- Resample to stereo 48000 Hz; high-pass 45 Hz and low-pass 12000 Hz; Extract source frames 580800–609600 (end exclusive after resampling); preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; retain selected frames 2991–19879, with up to 1 ms lead and 12 ms tail; Fade 1 ms in and 6 ms out; peak-adjust to 0.32; Canonicalize signed zero to positive zero.
- 16,888 stereo frames (0.351833333 seconds).
- Source SHA256: `2cdd171882e2079729ef3096eede848f6d254c1a9b21b7653dd86a24c65b313d`
- `coin.f32le` SHA256: `b99a690b9d6cb2347124d423b70be8c41780bb9f54727281e5e1d58f6723982e`

### sparkle

```plaintext
based on chimes.wav by Robin Lamb - https://opengameart.org/content/ui-sound-effects-button-clicks-user-feedback-notifications - License: CC0
```

- Download: <https://opengameart.org/sites/default/files/ui_wav.zip>
- Resample to stereo 48000 Hz; high-pass 65 Hz and low-pass 7000 Hz; Extract source frames 0–96231 (end exclusive); Trim outer near-silence below 0.003 of peak; retain selected frames 0–91178, with up to 1 ms lead and 12 ms tail; Fade 1 ms in and 20 ms out; peak-adjust to 0.32; Canonicalize signed zero to positive zero.
- 91,178 stereo frames (1.899541667 seconds).
- Source SHA256: `8d2a772df3931b0b341e6f2a956becf1699a7607ad5b6919e06e33b475626083`
- `sparkle.f32le` SHA256: `7b74785ca0f6a9c512b99994ef2cee5b2ee11754ad1160bc562e66d782c46a5f`

### suspense / cymbal (SfxOptionsRound6 E)

```plaintext
based on Reverse Cymbal Shiny by loganzsound - https://freesound.org/people/loganzsound/sounds/774635/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/774/774635_16682330-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 35 Hz and low-pass 16000 Hz; preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; keep resampled frames 0–139320 exclusive, including up to 1 ms lead and 12 ms tail; Fade 1 ms in and 12 ms out; peak-adjust to 0.32, for this audition; Canonicalize signed zero to positive zero.
- 139,320 stereo frames (2.902500000 seconds).
- Source SHA256: `362554c77dd4781d5b5d007197208435a1d7e60a465fcf0bc27b4f80bdc45884`
- `suspense.f32le` SHA256: `c2097cf76c92f10df99186e37176f1f0559fdd610a569dda961999b2a7766dc6`


### suspense-cinematic / cinematic (SfxOptionsRound3 C)

```plaintext
based on Riser Hit sfx 087 by AudioPapkin - https://freesound.org/people/AudioPapkin/sounds/751479/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/751/751479_8698658-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 35 Hz and low-pass 16000 Hz; preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; keep resampled frames 18162–244372 exclusive, including up to 1 ms lead and 12 ms tail; Fade 1 ms in and 12 ms out; peak-adjust to 0.32, for a cinematic reveal audition; Canonicalize signed zero to positive zero.
- 226,210 stereo frames (4.712708333 seconds).
- Source SHA256: `81643b3f58c81009d1a9438612202ecdfbbeecfc1afc3fae07eec3dc9ce29a82`
- `suspense-cinematic.f32le` SHA256: `b655133ec1b9cb4f1e9471a92f0cbcd7c8a3557ac8ebc3e8502f821a203943f9`


### suspense-harp / harp (SfxOptionsRound7 A)

```plaintext
based on Reversed Suspenseful Harp.wav by DeVern - https://freesound.org/people/DeVern/sounds/386054/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/386/386054_2866779-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 35 Hz and low-pass 16000 Hz; preserve original pitch and speed; Trim outer near-silence below 0.003 of peak; keep resampled frames 19389–145013 exclusive, including up to 1 ms lead and 12 ms tail; Fade 1 ms in and 12 ms out; peak-adjust to 0.32, for this audition; Canonicalize signed zero to positive zero.
- 125,624 stereo frames (2.617166667 seconds).
- Source SHA256: `daa253cfdbd8b4e30899e499c556eaae70bc4b2fff6971b80f658fc387aee38a`
- `suspense-harp.f32le` SHA256: `a9dbfd3e46a0f768bf7a43a287f23afe142a85663541a559bcbf7e2dfdf7bd9c`

### rewind

```plaintext
based on record rewind.mp3 by richienoodles - https://freesound.org/people/richienoodles/sounds/178555/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/178/178555_2551263-hq.mp3>
- Resample to stereo 48000 Hz; extract source frames 14400–93600 (end exclusive); Trim outer near-silence below 0.001 of peak: retain selected frames 0–62510 (end exclusive); Fade 0.5 ms in and 6 ms out; peak-adjust to 0.5; Canonicalize signed zero to positive zero.
- 62,510 stereo frames (1.302291667 seconds).
- Source SHA256: `9b1d83db516ee6eab233d37ea492188a9c6a549a0eb61dfc0d1a29879e0033bb`
- `rewind.f32le` SHA256: `aaba877231b106bac6a5b6a05f3c823b7a225ddc44ac5c8c33ceb2cdb072b756`

### tape_stop

```plaintext
based on Friendly UI App Jingle by TommasoMotteran - https://freesound.org/people/TommasoMotteran/sounds/858479/ - License: CC0
```

- Download: <https://cdn.freesound.org/previews/858/858479_18681946-hq.mp3>
- Resample to stereo 48000 Hz; high-pass 50 Hz and low-pass 9500 Hz; Extract source frames 4800–56640 (end exclusive after resampling); preserve original pitch and speed; 2-second varispeed slowdown from 1.0 to 0.03 source frames per output frame, stereo linear interpolation and gain (1-t)^0.35; no generated tones; Fade 1 ms in and 80 ms out; peak-adjust to 0.34; Canonicalize signed zero to positive zero.
- 96,000 stereo frames (2.000000000 seconds).
- Source SHA256: `7d3f4abbf58178ba121fe5bef9525ca21399d2396b753346a039c2cb181995c8`
- `tape_stop.f32le` SHA256: `44b93f59075abb46fec75f356c80c6058fb023cce081c0e9cc9bf8d5078d7729`

### modem

```plaintext
based on 0158.wav by Joseph SARDIN - https://bigsoundbank.com/internet-connection-2-s0158.html - License: CC0
```

- Download: <https://bigsoundbank.com/UPLOAD/bwf-en/0158.wav>
- Resample to stereo 48000 Hz; high-pass 35 Hz and low-pass 14000 Hz; Extract source frames 0–830261 (end exclusive after resampling); preserve original pitch and speed; Fade 1 ms in and 20 ms out; peak-adjust to 0.35; Canonicalize signed zero to positive zero.
- 830,261 stereo frames (17.297104167 seconds).
- Source SHA256: `84eacc0bbabc4a6b3243dd17d8aba1ec6a81bccf342c18a8d328fcda91b75173`
- `modem.f32le` SHA256: `f6bfcf6ff6da86a3ee8d82ea162bb0253a0600e666e49d10574d0dd3c16510cb`
