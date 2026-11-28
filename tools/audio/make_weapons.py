"""Waffen- und Einschlaggeräusche synthetisieren (reines Python).

Aufruf:  python tools/audio/make_weapons.py
Ergebnis: audio/sfx/shot_<waffe>.wav und hit_<größe>.wav (22,05 kHz, 16 Bit, mono).
  shot_bullet   Gewehr/MG: trockener Knall          shot_gatling  Gatling: kürzer, heller
  shot_flak     Flak: dumpfes Ploppen               shot_shell    Panzerkanone: schwerer Knall mit Nachhall
  shot_rocket   Rakete: Zischen beim Start          shot_artillery Geschütz: tiefer, ferner Donner
  shot_laser    Laser: abfallendes Sirren           shot_flame    Flammenwerfer: Fauchen
  shot_toxin    Giftsprüher: Zischen                shot_torpedo  Torpedo: Ausstoß und Platschen
  hit_small     kleiner Einschlag                   hit_big       großer Einschlag / Zerstörung
Das Spiel verteilt sie räumlich und leicht verstimmt (scripts/audio.gd, at()).
"""
import math, os, random, struct, wave

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "audio", "sfx")
TAU = math.tau
random.seed(23)


def n(sec):
    return int(sec * RATE)


def noise(sec, amp=1.0):
    return [amp * random.uniform(-1, 1) for _ in range(n(sec))]


def sweep(f0, f1, sec, amp=1.0, saw=0.0, expo=False):
    out, ph = [], 0.0
    N = n(sec)
    for i in range(N):
        t = i / max(1, N - 1)
        f = f0 * (f1 / f0) ** t if expo else f0 + (f1 - f0) * t
        ph += TAU * f / RATE
        v = math.sin(ph)
        if saw:
            v += saw * (2.0 * ((ph / TAU) % 1.0) - 1.0)
        out.append(amp * v)
    return out


def env(x, attack=0.001, decay=0.2, hold=0.0):
    out = []
    a = max(1, n(attack))
    h = n(hold)
    for i, v in enumerate(x):
        if i < a:
            e = i / a
        elif i < a + h:
            e = 1.0
        else:
            e = math.exp(-6.9 * (i - a - h) / (decay * RATE))
        out.append(v * e)
    return out


def lowpass(x, f):
    a = 1 - math.exp(-TAU * f / RATE)
    y, s = [], 0.0
    for v in x:
        s += a * (v - s)
        y.append(s)
    return y


def highpass(x, f):
    lp = lowpass(x, f)
    return [v - l for v, l in zip(x, lp)]


def band(x, lo, hi):
    return lowpass(highpass(x, lo), hi)


def mix(*parts, offsets=None):
    offsets = offsets or [0.0] * len(parts)
    length = max(len(p) + n(o) for p, o in zip(parts, offsets))
    out = [0.0] * length
    for p, o in zip(parts, offsets):
        s = n(o)
        for i, v in enumerate(p):
            out[s + i] += v
    return out


def gain(x, g):
    return [v * g for v in x]


def soft(x, drive=1.0):
    return [math.tanh(v * drive) for v in x]


def fade_tail(x, sec=0.02):
    k = n(sec)
    for i in range(min(k, len(x))):
        x[-1 - i] *= i / k
    return x


def save(name, x, peak=0.8):
    x = fade_tail(list(x))
    m = max(abs(v) for v in x) or 1.0
    k = peak / m
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(struct.pack("<%dh" % len(x), *[max(-32767, min(32767, int(v * k * 32767))) for v in x]))
    print("ok", name, "%.2f s" % (len(x) / RATE))


def thump(f0, f1, sec, amp=1.0):
    return env(sweep(f0, f1, sec, amp, expo=True), 0.001, sec * 0.8)


# Gewehr/MG: scharfer Rauschknall, kleiner Körper, kurzer Nachhall
crack = env(band(noise(0.12, 1.0), 900, 6000), 0.0005, 0.05)
body = thump(260, 90, 0.12, 0.7)
tail = env(lowpass(noise(0.35, 0.25), 1400), 0.01, 0.3)
save("shot_bullet", soft(mix(crack, body, tail), 1.8))

# Gatling: noch kürzer und heller, damit schnelle Folgen nicht verschwimmen
save("shot_gatling", soft(mix(env(band(noise(0.06, 1.0), 1500, 8000), 0.0003, 0.03), thump(400, 160, 0.06, 0.5)), 1.6))

# Flak: dumpfes, hohles Ploppen mit Metallklang
save("shot_flak", soft(mix(thump(180, 60, 0.25, 1.0), env(band(noise(0.15, 0.8), 500, 2500), 0.0005, 0.07),
                           env(sweep(900, 700, 0.2, 0.15), 0.001, 0.15)), 1.5))

# Panzerkanone: schwerer Schlag, Knall, grollender Nachhall
save("shot_shell", soft(mix(thump(120, 38, 0.6, 1.0), env(band(noise(0.2, 1.0), 600, 5000), 0.0005, 0.09),
                            env(lowpass(noise(1.1, 0.6), 500), 0.02, 0.9)), 1.7))

# Rakete: kurzer Zündknall, dann Zischen, das leiser wird und absinkt
hiss = band(noise(0.9, 1.0), 1200, 6000)
hiss = [v * math.exp(-3.0 * i / len(hiss)) for i, v in enumerate(hiss)]
save("shot_rocket", soft(mix(env(hiss, 0.02, 0.85, hold=0.15), thump(200, 80, 0.15, 0.6), env(sweep(600, 300, 0.7, 0.12, saw=0.4), 0.03, 0.6)), 1.3))

# Geschütz: tiefer Donner, wie aus der Ferne (weich, ohne hohen Knall)
save("shot_artillery", soft(mix(thump(80, 30, 0.9, 1.0), env(lowpass(noise(1.4, 0.8), 380), 0.01, 1.2),
                                env(band(noise(0.15, 0.4), 300, 1800), 0.001, 0.08)), 1.6))

# Laser: abfallendes Sirren mit Obertönen
save("shot_laser", mix(env(sweep(2400, 500, 0.32, 0.6, saw=0.25, expo=True), 0.002, 0.3),
                       env(sweep(1200, 260, 0.32, 0.4, expo=True), 0.002, 0.28),
                       env(band(noise(0.1, 0.2), 3000, 8000), 0.001, 0.05)))

# Flammenwerfer: Fauchen mit Flackern
roar = lowpass(noise(0.7, 1.0), 900)
roar = [v * (0.7 + 0.3 * math.sin(TAU * 13 * i / RATE + math.sin(TAU * 3 * i / RATE))) for i, v in enumerate(roar)]
save("shot_flame", soft(env(mix(roar, band(noise(0.7, 0.4), 1500, 4000)), 0.04, 0.6, hold=0.25), 1.4))

# Giftsprüher: feuchtes Zischen
save("shot_toxin", env(mix(band(noise(0.6, 1.0), 2000, 7000), lowpass(noise(0.6, 0.3), 600)), 0.03, 0.5, hold=0.2))

# Torpedo: Druckluftstoß, Platschen, Blubbern
plop = env(sweep(300, 90, 0.25, 0.8, expo=True), 0.002, 0.2)
splash = env(band(noise(0.5, 0.9), 400, 3000), 0.005, 0.4)
bub = [0.25 * math.sin(TAU * (180 + 60 * math.sin(TAU * 7 * i / RATE)) * i / RATE) for i in range(n(0.6))]
save("shot_torpedo", mix(plop, splash, env(bub, 0.05, 0.5), offsets=[0, 0.02, 0.1]))

# Einschläge: klein (Granate, Rakete) und groß (Bombe, Zerstörung)
save("hit_small", soft(mix(thump(140, 45, 0.45, 1.0), env(band(noise(0.5, 1.0), 300, 3500), 0.001, 0.35),
                           env(lowpass(noise(0.8, 0.4), 700), 0.02, 0.7)), 1.6))
save("hit_big", soft(mix(thump(70, 25, 1.1, 1.0), env(lowpass(noise(1.3, 1.0), 1200), 0.002, 1.0),
                         env(lowpass(noise(2.0, 0.6), 260), 0.06, 1.8), env(band(noise(0.6, 0.3), 2000, 6000), 0.2, 0.5),
                         offsets=[0, 0, 0.1, 0.25]), 1.5))
