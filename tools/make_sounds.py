#!/usr/bin/env python3
"""Makes the addon's own sounds from recordings on freesound.org: cuts them, and makes them equally loud.

    pip install soundfile numpy && python3 tools/make_sounds.py      -> LootTally/Sounds/*.ogg

Where they come from and their licences: LootTally/Sounds/CREDITS.txt.
"""
import io
import pathlib
import urllib.request

import numpy as np
import soundfile

OUT = pathlib.Path(__file__).resolve().parent.parent / "LootTally/Sounds"
LOUDNESS = 0.14
SOUNDS = {  # name: recording, from and to (seconds)
    "CashRegister": ("209/209578_2558531", 0.05, 2.0),
    "CoinsAndBell": ("443/443334_1943411", 0.02, 1.9),
    "FallingCoins": ("347/347229_6323390", 0.66, 2.1),
}

for name, (recording, start, end) in SOUNDS.items():
    with urllib.request.urlopen(f"https://cdn.freesound.org/previews/{recording}-hq.ogg") as answer:
        sound, rate = soundfile.read(io.BytesIO(answer.read()), always_2d=True)
    sound = sound[int(start * rate):int(end * rate)]
    part = rate // 20
    loud = sorted(np.sqrt((sound[i:i + part] ** 2).mean()) for i in range(0, len(sound), part))[-8:]
    sound = sound * LOUDNESS / np.mean(loud)
    high = np.abs(sound) > 0.6  # single peaks are rounded off instead of cut
    sound[high] = np.sign(sound[high]) * (0.6 + 0.35 * np.tanh((np.abs(sound[high]) - 0.6) / 0.35))
    fade = int(0.25 * rate)
    sound[-fade:] *= np.linspace(1, 0, fade)[:, None]
    soundfile.write(OUT / f"{name}.ogg", sound, rate, format="OGG", subtype="VORBIS")
    print(f"{name}: {len(sound) / rate:.2f} s, peak {np.abs(sound).max():.2f}")
