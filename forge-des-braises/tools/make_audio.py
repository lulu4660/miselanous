"""Pre-render the game's sound effects and music loop (offline, numpy).

Usage: python3 tools/make_audio.py   (run from forge-des-braises/)
Writes assets/audio/*.wav and assets/audio/music.mp3 (needs ffmpeg).
"""
import subprocess
import wave
from pathlib import Path

import numpy as np

SR = 32000
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "audio"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(7)


def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def env(dur, a=0.002, d=0.2, curve=1.0):
    t = t_axis(dur)
    e = np.minimum(1, t / max(a, 1e-4)) * np.exp(-np.maximum(0, t - a) / d) ** curve
    return e


def fade(x, ms=6):
    n = int(SR * ms / 1000)
    if n and len(x) > 2 * n:
        x[:n] *= np.linspace(0, 1, n)
        x[-n:] *= np.linspace(1, 0, n)
    return x


def lowpass(x, cutoff):
    # one-pole low-pass, cutoff may be an array
    cutoff = np.broadcast_to(cutoff, x.shape)
    y = np.zeros_like(x)
    acc = 0.0
    k = 1 - np.exp(-2 * np.pi * cutoff / SR)
    for i in range(len(x)):
        acc += k[i] * (x[i] - acc)
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def noise(dur):
    return rng.uniform(-1, 1, int(dur * SR))


def reverb(x, seconds=1.2, mix=0.25, damp=3000):
    n = int(seconds * SR)
    ir = rng.uniform(-1, 1, n) * np.exp(-np.arange(n) / (SR * seconds / 6))
    ir = lowpass(ir, damp)
    ir /= np.sqrt((ir ** 2).sum())
    size = len(x) + n
    nfft = 1 << (size - 1).bit_length()
    wet = np.fft.irfft(np.fft.rfft(x, nfft) * np.fft.rfft(ir, nfft), nfft)[:size]
    out = np.concatenate([x, np.zeros(n)])
    return out * (1 - mix) + wet * mix * 1.4


def norm(x, peak=0.89):
    m = np.max(np.abs(x)) or 1
    return x / m * peak


def save(name, x, peak=0.89):
    x = fade(norm(x, peak).astype(np.float64))
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print(name, f"{len(x) / SR:.2f}s")


def metal(freq, dur, partials=((1, 1), (2.76, 0.6), (5.4, 0.35), (8.93, 0.2)), decay=0.35):
    t = t_axis(dur)
    out = np.zeros_like(t)
    for ratio, amp in partials:
        f = freq * ratio
        out += amp * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / (decay / ratio ** 0.4))
    return out


# ---------------------------------------------------------------- SFX
def sfx_anvil(pitch=1.0, name="anvil"):
    dur = 1.1
    x = metal(620 * pitch, dur, ((1, 1), (2.41, 0.7), (3.93, 0.5), (5.86, 0.35), (8.1, 0.2)), 0.42)
    click = noise(dur) * env(dur, 0.0005, 0.012) * 0.9
    thump = np.sin(2 * np.pi * 95 * t_axis(dur)) * env(dur, 0.001, 0.05) * 0.6
    save(name, reverb(x + highpass(click, 1500) + thump, 0.9, 0.22))


def sfx_slash():
    dur = 0.22
    t = t_axis(dur)
    n = noise(dur)
    sweep = 900 + 5000 * (t / dur)
    x = highpass(lowpass(n, sweep), 500) * np.sin(np.pi * np.minimum(1, t / dur)) ** 1.5
    save("slash", x, 0.6)


def sfx_hit(name="hit", bright=0.0):
    dur = 0.25
    t = t_axis(dur)
    f = 160 * np.exp(-t * 18) + 50
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(dur, 0.001, 0.07)
    crunch = lowpass(noise(dur), 2500) * env(dur, 0.0005, 0.03) * 1.2
    x = body + crunch
    if bright:
        x += bright * metal(1500, dur, ((1, 1), (2.3, 0.5)), 0.12)
    save(name, x)


def sfx_death():
    dur = 0.55
    t = t_axis(dur)
    f = 420 * np.exp(-t * 5) + 60
    tone = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * 0.25 * env(dur, 0.002, 0.18)
    poof = lowpass(noise(dur), 1800 * np.exp(-t * 4) + 200) * env(dur, 0.005, 0.2)
    save("death", reverb(tone + poof * 1.3, 0.6, 0.2))


def sfx_roar():
    dur = 1.4
    t = t_axis(dur)
    f = 70 + 25 * np.sin(2 * np.pi * 5 * t) + 40 * np.exp(-t * 2)
    ph = np.cumsum(f) / SR
    saw = 2 * (ph % 1) - 1
    grit = lowpass(noise(dur), 900) * 0.6
    x = np.tanh(3 * (saw + grit)) * env(dur, 0.12, 0.6)
    save("roar", reverb(lowpass(x, 1400), 1.2, 0.3), 0.8)


def chime(notes, step=0.07, dur=1.6, shimmer=False):
    total = step * len(notes) + dur
    out = np.zeros(int(total * SR))
    for i, n in enumerate(notes):
        f = 440 * 2 ** ((n - 69) / 12)
        tone = metal(f, dur, ((1, 1), (2, 0.25), (3.01, 0.12), (4.2, 0.05)), 0.5)
        s = int(i * step * SR)
        out[s:s + len(tone)] += tone * (0.8 + 0.2 * i / max(1, len(notes)))
    if shimmer:
        t = t_axis(total)
        sh = highpass(noise(total), 6000) * 0.12 * np.exp(-t / 0.8) * (0.5 + 0.5 * np.sin(2 * np.pi * 13 * t))
        out += sh
    return reverb(out, 1.4, 0.3)


def sfx_reveals():
    save("reveal0", chime([69], dur=0.8), 0.55)
    save("reveal1", chime([69, 76], dur=1.0), 0.6)
    save("reveal2", chime([69, 73, 76, 81], dur=1.2), 0.7)
    save("reveal3", chime([62, 69, 74, 78, 81, 86, 90], step=0.06, dur=1.6, shimmer=True), 0.85)


def sfx_equip():
    dur = 0.35
    x = metal(900, dur, ((1, 1), (1.53, 0.8), (2.9, 0.4)), 0.08)
    x2 = metal(1250, dur, ((1, 1), (1.7, 0.6)), 0.06)
    out = np.zeros(int(0.42 * SR))
    out[: len(x)] += x
    s = int(0.06 * SR)
    out[s:s + len(x2)] += x2 * 0.8
    out += lowpass(noise(0.42), 3000) * env(0.42, 0.001, 0.02) * 0.5
    save("equip", reverb(out, 0.5, 0.15), 0.7)


def sfx_whoosh_big():
    dur = 0.6
    t = t_axis(dur)
    x = lowpass(noise(dur), 300 + 2500 * np.sin(np.pi * t / dur) ** 2) * np.sin(np.pi * t / dur) ** 2
    save("whoosh", x, 0.6)


def sfx_upgrade():
    out = np.zeros(int(2.6 * SR))
    for k, p in enumerate((1.0, 1.12, 1.26)):
        x = metal(520 * p, 1.0, ((1, 1), (2.41, 0.7), (3.93, 0.45)), 0.4)
        s = int(k * 0.16 * SR)
        out[s:s + len(x)] += x * (0.7 + 0.15 * k)
    c = chime([62, 66, 69, 74, 78, 81], step=0.05, dur=1.4, shimmer=True)
    s = int(0.5 * SR)
    out[s:s + len(c)] += c[: len(out) - s] * 0.9
    save("upgrade", reverb(out, 1.0, 0.2))


# ---------------------------------------------------------------- MUSIC
BPM = 96
EIGHTH = 60 / BPM / 2


def midi(n):
    return 440 * 2 ** ((n - 69) / 12)


NOTE = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8,
        "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def n2m(s):
    name, octv = s[:-1], int(s[-1])
    return 12 * (octv + 1) + NOTE[name]


MELODY = [
    [("D5", 2), ("F5", 1), ("A5", 1), ("G5", 2), ("F5", 2)],
    [("D5", 3), ("C5", 1), ("D5", 2), ("F5", 2)],
    [("C5", 2), ("A4", 1), ("C5", 1), ("F5", 2), ("E5", 2)],
    [("E5", 4), ("D5", 2), ("C5", 2)],
    [("D5", 2), ("F5", 1), ("A5", 1), ("D6", 2), ("C6", 2)],
    [("Bb5", 2), ("A5", 2), ("F5", 2), ("D5", 2)],
    [("G5", 3), ("F5", 1), ("E5", 2), ("D5", 2)],
    [("C#5", 4), ("E5", 2), ("A5", 2)],
    [("F5", 2), ("G5", 1), ("A5", 1), ("Bb5", 2), ("A5", 2)],
    [("G5", 2), ("A5", 1), ("G5", 1), ("E5", 2), ("C5", 2)],
    [("F5", 2), ("E5", 1), ("F5", 1), ("A5", 2), ("D6", 2)],
    [("D6", 6), (None, 2)],
    [("Bb5", 2), ("A5", 2), ("G5", 2), ("D5", 2)],
    [("E5", 2), ("F5", 1), ("E5", 1), ("C#5", 2), ("A4", 2)],
    [("D5", 2), ("F5", 2), ("A5", 2), ("F5", 2)],
    [("E5", 4), ("C#5", 2), ("A4", 2)],
]
CHORDS = ["Dm", "Bb", "F", "C", "Dm", "Bb", "Gm", "A", "Bb", "C", "Dm", "Dm", "Gm", "A", "Dm", "A"]
CHORD_NOTES = {
    "Dm": ["D3", "F3", "A3"], "Bb": ["Bb2", "D3", "F3"], "F": ["F2", "A2", "C3"], "C": ["C3", "E3", "G3"],
    "Gm": ["G2", "Bb2", "D3"], "A": ["A2", "C#3", "E3"],
}


def osc_square(f, dur, duty=0.5):
    t = t_axis(dur)
    ph = (f * t) % 1
    return np.where(ph < duty, 1.0, -1.0)


def osc_tri(f, dur):
    t = t_axis(dur)
    ph = (f * t) % 1
    return 4 * np.abs(ph - 0.5) - 1


def place(buf, start, x):
    s = int(start * SR)
    e = min(len(buf), s + len(x))
    buf[s:e] += x[: e - s]


def music():
    bars = len(MELODY)
    total = bars * 8 * EIGHTH
    n = int(total * SR)
    lead = np.zeros(n + SR * 3)
    bass = np.zeros_like(lead)
    arp = np.zeros_like(lead)
    drums = np.zeros_like(lead)
    pad = np.zeros_like(lead)

    for b, bar in enumerate(MELODY):
        t0 = b * 8 * EIGHTH
        pos = 0
        for note, d in bar:
            if note:
                dur = d * EIGHTH
                f = midi(n2m(note))
                tt = t_axis(dur * 1.05)
                vib = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * tt) * np.minimum(1, tt / 0.25)
                ph = np.cumsum(f * vib) / SR
                sq = np.where((ph % 1) < 0.5, 1.0, -1.0) * 0.6 + (4 * np.abs((ph % 1) - 0.5) - 1) * 0.4
                e = np.minimum(1, tt / 0.01) * np.exp(-tt / (0.9 + dur)) * np.minimum(1, (dur * 1.05 - tt) / 0.03)
                place(lead, t0 + pos * EIGHTH, sq * e)
            pos += d
        # bass: eighth notes on chord root with octave jumps
        root = n2m(CHORD_NOTES[CHORDS[b]][0]) - 12
        for i in range(8):
            m = root + (12 if i in (3, 7) else 0)
            dur = EIGHTH * 0.9
            tt = t_axis(dur)
            e = np.exp(-tt / 0.18) * np.minimum(1, (dur - tt) / 0.01)
            place(bass, t0 + i * EIGHTH, osc_tri(midi(m), dur) * e)
        # arp: 16ths over chord tones, two octaves up
        notes = [n2m(x) + 12 for x in CHORD_NOTES[CHORDS[b]]]
        seq = notes + [notes[0] + 12] + notes[::-1][1:] + [notes[1] + 12]
        for i in range(16):
            m = seq[i % len(seq)]
            dur = EIGHTH / 2
            tt = t_axis(dur)
            place(arp, t0 + i * EIGHTH / 2, osc_square(midi(m), dur, 0.25) * np.exp(-tt / 0.06))
        # pad: soft detuned saws through low-pass
        for x in CHORD_NOTES[CHORDS[b]]:
            f = midi(n2m(x) + 12)
            dur = 8 * EIGHTH
            tt = t_axis(dur + 0.3)
            s = sum(2 * ((f * dt * tt) % 1) - 1 for dt in (0.997, 1.0, 1.004)) / 3
            e = np.minimum(1, tt / 0.4) * np.minimum(1, np.maximum(0, (dur + 0.3 - tt)) / 0.4)
            place(pad, t0, s * e)
        # drums
        for i in range(8):
            ts = t0 + i * EIGHTH
            if i in (0, 4) or (i == 6 and b % 2):
                dur = 0.3
                tt = t_axis(dur)
                f = 50 + 110 * np.exp(-tt * 30)
                place(drums, ts, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt / 0.12) * 1.0)
            if i in (2, 6):
                dur = 0.25
                tt = t_axis(dur)
                place(drums, ts, highpass(noise(dur), 900) * np.exp(-tt / 0.06) * 0.45)
            place(drums, ts, highpass(noise(0.05), 7000) * np.exp(-t_axis(0.05) / 0.012) * (0.22 if i % 2 else 0.12))
        if b % 4 == 3:  # anvil strike accent at end of every phrase
            place(drums, t0 + 7 * EIGHTH, metal(620, 0.8, ((1, 1), (2.41, 0.6), (3.93, 0.4)), 0.3) * 0.35)

    pad = lowpass(pad, 900)
    mix = lead * 0.17 + bass * 0.32 + arp * 0.05 + pad * 0.09 + drums * 0.28
    mix = reverb(mix, 1.6, 0.22, 2600)
    # fold the reverb tail back onto the start so the loop is seamless
    tail = mix[n:]
    mix = mix[:n].copy()
    mix[: len(tail)] += tail[: n]
    mix = norm(mix, 0.8)
    data = (np.clip(mix, -1, 1) * 32767).astype("<i2")
    tmp = OUT / "_music.wav"
    with wave.open(str(tmp), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(tmp), "-ar", "44100", "-b:a", "96k",
                    str(OUT / "music.mp3")], check=True)
    tmp.unlink()
    print("music", f"{total:.2f}s")


if __name__ == "__main__":
    sfx_anvil()
    sfx_anvil(1.18, "anvil2")
    sfx_slash()
    sfx_hit()
    sfx_hit("crit", 0.9)
    sfx_death()
    sfx_roar()
    sfx_reveals()
    sfx_equip()
    sfx_whoosh_big()
    sfx_upgrade()
    music()
