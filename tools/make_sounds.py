"""Generates the game's sounds and music, so no recorded audio is needed. The
tune is original, written here, and free to use.

Run from the project folder:  python tools/make_sounds.py
"""
import math
import pathlib
import random
import struct
import wave

RATE = 22050
OUT = pathlib.Path("audio")


def write(name, samples):
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32000)) for s in samples))


def tone(freq, seconds, volume=0.5):
    n = int(RATE * seconds)
    # Short fades stop clicks at both ends.
    return [volume * math.sin(2 * math.pi * freq * i / RATE)
            * min(1.0, i / 200, (n - i) / 600) for i in range(n)]


def engine():
    # Whole cycles of 80 Hz, so the loop has no seam.
    n = RATE // 2
    out = []
    for i in range(n):
        t = i / RATE
        buzz = sum(math.sin(2 * math.pi * 80 * h * t) / h for h in (1, 2, 3, 5))
        throb = 0.85 + 0.15 * math.sin(2 * math.pi * 20 * t)
        out.append(0.28 * buzz * throb)
    return out


def noise(seconds, volume, smooth, decay):
    random.seed(1)
    out, level = [], 0.0
    for i in range(int(RATE * seconds)):
        level += (random.uniform(-1, 1) - level) * smooth
        out.append(volume * level * math.exp(-decay * i / RATE))
    return out


def whoosh():
    """Nitro: hiss that swells and fades over a rising tone."""
    random.seed(3)
    n = int(RATE * 0.9)
    out, level, phase = [], 0.0, 0.0
    for i in range(n):
        t = i / n
        level += (random.uniform(-1, 1) - level) * (0.15 + 0.5 * t)
        phase += 2 * math.pi * (140 + 420 * t) / RATE
        swell = min(1.0, t * 8) * (1 - t)
        out.append(swell * (0.9 * level + 0.25 * math.sin(phase)))
    return out


def music():
    """Eight bars at 132 beats a minute: bass, an arpeggio and a drum beat."""
    beat = 60 / 132
    n = int(RATE * beat * 32)
    out = [0.0] * n

    def add(start, samples):
        at = int(RATE * start)
        for i, s in enumerate(samples):
            out[(at + i) % n] += s

    def note(semitones, seconds, volume, shape):
        freq = 440 * 2 ** (semitones / 12)
        count = int(RATE * seconds)
        return [volume * shape((freq * i / RATE) % 1)
                * min(1.0, i / 80) * (1 - i / count) for i in range(count)]

    def square(p):
        return 1.0 if p < 0.5 else -1.0

    def triangle(p):
        return 4 * abs(p - 0.5) - 1

    # A minor, F, C, G: two bars each, as semitones from A4.
    chords = [(-24, (0, 3, 7)), (-28, (-4, 0, 3)), (-21, (3, 7, 10)), (-26, (-2, 2, 5))]
    random.seed(7)
    for bar in range(8):
        root, notes = chords[bar // 2]
        for eighth in range(8):
            start = (bar * 4 + eighth / 2) * beat
            add(start, note(root + (12 if eighth % 2 else 0), beat / 2, 0.30, triangle))
            tune = notes[(eighth * 2 + bar % 2) % 3] + (12 if eighth in (3, 7) else 0)
            add(start, note(tune, beat * 0.4, 0.09, square))
            # Hi-hat on every off beat.
            if eighth % 2:
                add(start, [random.uniform(-0.07, 0.07) * (1 - i / 700) for i in range(700)])
        for pulse in range(4):
            start = (bar * 4 + pulse) * beat
            if pulse % 2 == 0:  # kick: a falling thump
                add(start, [0.5 * math.sin(2 * math.pi * (110 - i / 40) * i / RATE)
                            * (1 - i / 2600) for i in range(2600)])
            else:  # snare
                add(start, [random.uniform(-0.22, 0.22) * (1 - i / 2200) ** 2
                            for i in range(2200)])
    return out


OUT.mkdir(parents=True, exist_ok=True)
write("engine", engine())
write("nitro", whoosh())
write("music", music())
write("beep", tone(520, 0.18))
write("go", tone(1040, 0.45))
write("crash", noise(0.45, 2.2, 0.25, 9))
write("scrape", noise(0.18, 0.9, 0.7, 12))
write("lap", tone(660, 0.1) + tone(880, 0.18))
write("finish", tone(523, 0.14) + tone(659, 0.14) + tone(784, 0.14) + tone(1047, 0.4))
