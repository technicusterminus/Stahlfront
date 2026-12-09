"""Donner synthetisieren (reines Python) für das Gewitter bei starkem Regen.

Aufruf:  python tools/audio/make_thunder.py
Ergebnis: audio/sfx/thunder_near.wav (scharfes Krachen, dann Grollen) und
          audio/sfx/thunder_far.wav (nur dumpfes, rollendes Grollen), je 22,05 kHz, 16 Bit, mono.
"""
import math, os, random, struct, wave

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "audio", "sfx")
TAU = math.tau


def n(sec):
    return int(sec * RATE)


def lowpass(x, f):
    a = 1 - math.exp(-TAU * f / RATE)
    y, s = [], 0.0
    for v in x:
        s += a * (v - s)
        y.append(s)
    return y


def highpass(x, f):
    lo = lowpass(x, f)
    return [v - l for v, l in zip(x, lo)]


def brown(sec, rnd):
    """Brauner Lärm: aufsummiertes Rauschen mit leichtem Rückzug zur Mitte, tief und wummernd."""
    out, s = [], 0.0
    for _ in range(n(sec)):
        s = s * 0.996 + rnd.uniform(-1, 1) * 0.08
        out.append(s)
    return out


def rolls(sec, count, rnd, first=0.0):
    """Hüllkurve aus mehreren Grollstößen, die nacheinander anschwellen und abklingen."""
    N = n(sec)
    e = [0.0] * N
    t = first
    for k in range(count):
        amp = (1.0 - 0.7 * k / max(1, count - 1)) * rnd.uniform(0.7, 1.0)
        rise = rnd.uniform(0.06, 0.18)
        decay = rnd.uniform(0.5, 1.1)
        start = n(t)
        for i in range(start, N):
            d = (i - start) / RATE
            v = amp * (d / rise if d < rise else math.exp(-3.0 * (d - rise) / decay))
            if v > e[i]:
                e[i] = v
        t += rnd.uniform(0.35, 0.8)
        if t > sec - 0.5:
            break
    return e


def fade_out(x, sec):
    m = n(sec)
    L = len(x)
    return [v * (1.0 if i < L - m else (L - i) / m) for i, v in enumerate(x)]


def save(name, x, peak=0.85):
    top = max(1e-9, max(abs(v) for v in x))
    g = peak / top
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, v * g)) * 32767)) for v in x))
    print("geschrieben", path)


def thunder_near():
    rnd = random.Random(41)
    sec = 4.2
    # Krachen: helles Rauschen, sehr kurz und scharf, mit etwas Mittenanteil für das "Reißen"
    crack_n = [rnd.uniform(-1, 1) for _ in range(n(0.5))]
    crack = highpass(crack_n, 900)
    crack = [v * math.exp(-i / (RATE * 0.05)) for i, v in enumerate(crack)]
    snap = lowpass(crack_n, 1400)
    snap = [v * 1.6 * math.exp(-i / (RATE * 0.12)) for i, v in enumerate(snap)]
    # Grollen: tiefer brauner Lärm, in mehreren Stößen
    body = lowpass(brown(sec, rnd), 170)
    env = rolls(sec, 5, rnd, first=0.02)
    rumble = [v * e * 5.0 for v, e in zip(body, env)]
    out = [0.0] * n(sec)
    for i, v in enumerate(rumble):
        out[i] += v
    for i, v in enumerate(crack):
        out[i] += v * 7.0
    for i, v in enumerate(snap):
        out[i] += v * 3.5
    return fade_out(out, 0.6)


def thunder_far():
    rnd = random.Random(77)
    sec = 5.0
    body = lowpass(lowpass(brown(sec, rnd), 110), 140)
    env = rolls(sec, 6, rnd, first=0.15)
    out = [v * e * 5.0 for v, e in zip(body, env)]
    return fade_out(out, 0.8)


save("thunder_near", thunder_near(), 0.9)
save("thunder_far", thunder_far(), 0.75)
