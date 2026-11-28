"""Fahrgeräusche synthetisieren (reines Python): nahtlose Schleifen je Antriebsart.

Aufruf:  python tools/audio/make_engines.py
Ergebnis: audio/sfx/engine_<art>.wav (22,05 kHz, 16 Bit, mono, genau 2 s, Anfang und Ende passen aneinander).
  engine_tank  Kettenfahrzeug: tiefer Diesel, Rumpeln, Kettenglieder klacken
  engine_car   Radfahrzeug: mittlerer Diesel, Reifenrauschen
  engine_bike  Krad: heller, knatternder Zweitakter
  engine_boat  Boot: dumpfer Motor und Bugwelle
Tonhöhe und Lautstärke regelt das Spiel nach dem Tempo (scripts/audio.gd, engines()).
Damit die Schleife nahtlos ist, laufen alle Takte ganzzahlig oft durch die 2 s, Rauschen wird am Ende überblendet.
"""
import math, os, random, struct, wave

RATE = 22050
L = 2.0
N = int(L * RATE)
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "audio", "sfx")
TAU = math.tau
random.seed(11)


def lowpass(x, f, passes=1):
    a = 1 - math.exp(-TAU * f / RATE)
    for _ in range(passes):
        # zweimal durchlaufen, damit der Filter am Schleifenanfang eingeschwungen ist
        s = 0.0
        for v in x:
            s += a * (v - s)
        y = []
        for v in x:
            s += a * (v - s)
            y.append(s)
        x = y
    return x


def highpass(x, f):
    lp = lowpass(x, f)
    return [v - l for v, l in zip(x, lp)]


def loop_noise(f_lp, amp=1.0, f_hp=0.0):
    """Gefiltertes Rauschen, dessen Ende nahtlos in den Anfang übergeht."""
    F = int(0.25 * RATE)
    x = [random.uniform(-1, 1) for _ in range(N + F)]
    x = lowpass(x, f_lp)
    if f_hp > 0.0:
        x = highpass(x, f_hp)
    y = x[:N]
    for i in range(F):
        t = i / F
        y[i] = x[i] * t + x[N + i] * (1.0 - t)
    m = max(abs(v) for v in y) or 1.0
    return [v / m * amp for v in y]


def firing(f, sharp, amp=1.0, jitter=0.35, odd=0.0):
    """Zündfolge: ein abklingender Druckstoß je Takt, Stärke je Takt leicht verschieden (wiederholt sich je Schleife)."""
    f = round(f * L) / L
    cycles = int(round(f * L))
    g = [1.0 + random.uniform(-jitter, jitter) for _ in range(cycles)]
    out = []
    for i in range(N):
        t = i / RATE * f
        k = int(t) % cycles
        p = t - int(t)
        v = math.exp(-p * sharp) - math.exp(-sharp)
        if odd and k % 2:
            v *= 1.0 - odd
        out.append(v * g[k] * amp)
    mean = sum(out) / len(out)
    return [v - mean for v in out]


def sine(f, amp=1.0):
    f = round(f * L) / L
    return [amp * math.sin(TAU * f * i / RATE) for i in range(N)]


def clicks(rate, f_lo, f_hi, amp, dur=0.018):
    """Kurze metallische Klacker im gleichmäßigen Takt (Kettenglieder), ganzzahlig oft je Schleife."""
    count = int(round(rate * L))
    out = [0.0] * N
    for c in range(count):
        start = int(c * N / count + random.uniform(-0.01, 0.01) * RATE) % N
        f = random.uniform(f_lo, f_hi)
        a = amp * random.uniform(0.6, 1.0)
        for j in range(int(dur * 3 * RATE)):
            e = math.exp(-j / (dur * RATE))
            v = (math.sin(TAU * f * j / RATE) * 0.7 + random.uniform(-1, 1) * 0.3) * e * a
            out[(start + j) % N] += v
    return out


def mix(*parts):
    return [sum(vals) for vals in zip(*parts)]


def soft(x, drive):
    return [math.tanh(v * drive) for v in x]


def save(name, x, peak=0.7):
    m = max(abs(v) for v in x) or 1.0
    k = peak / m
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(struct.pack("<%dh" % len(x), *[max(-32767, min(32767, int(v * k * 32767))) for v in x]))
    print("ok", name, "%.2f s" % (len(x) / RATE))


# Kettenfahrzeug: Diesel um 27 Hz, Unterton, Rumpeln, Kettenglieder 9 je Sekunde
tank = mix(
    lowpass(firing(27.0, 5.0, 1.0, 0.3, odd=0.25), 380, 2),
    sine(13.5, 0.35),
    loop_noise(220, 0.35),
    lowpass(clicks(9.0, 1400, 2600, 0.5), 3500),
    loop_noise(2500, 0.05, 900))
save("engine_tank", soft(tank, 1.6))

# Radfahrzeug: Diesel um 41 Hz, etwas Brummen, Reifenrauschen
car = mix(
    lowpass(firing(41.0, 7.0, 1.0, 0.25), 650, 2),
    sine(20.5, 0.2),
    loop_noise(400, 0.25),
    loop_noise(3000, 0.07, 700))
save("engine_car", soft(car, 1.4))

# Krad: Zweitakter um 74 Hz, scharf und leicht übersteuert
bike = mix(
    lowpass(firing(74.0, 14.0, 1.0, 0.4, odd=0.15), 1800, 2),
    loop_noise(900, 0.12),
    loop_noise(4000, 0.04, 1500))
save("engine_bike", soft(bike, 2.6))

# Boot: dumpfer Motor um 31 Hz, Bugwelle schwillt zweimal je Schleife an und ab
wash = loop_noise(1100, 0.5, 120)
wash = [v * (0.75 + 0.25 * math.sin(TAU * 1.0 * i / RATE)) for i, v in enumerate(wash)]
boat = mix(
    lowpass(firing(31.0, 6.0, 1.0, 0.3), 320, 2),
    sine(15.5, 0.3),
    wash)
save("engine_boat", soft(boat, 1.3))

# ---------------------------------------------------------------- Luftfahrzeuge
# Hubschrauber: Rotorblattschlag 19 je Sekunde, darunter Turbinensingen
slap = []
for i in range(N):
    t = i / RATE * 19.0
    p = t - int(t)
    slap.append(math.exp(-p * 9.0))
mean = sum(slap) / len(slap)
slap = lowpass([v - mean for v in slap], 500, 2)
rotor = mix(
    slap,
    [v * 0.5 for v in loop_noise(700, 1.0)],
    [v * (0.5 + 0.5 * s) for v, s in zip(loop_noise(1800, 0.25, 600), [x / (max(slap) or 1) for x in slap])],
    sine(1150.0, 0.03),
    sine(1725.0, 0.015))
save("engine_rotor", soft(rotor, 1.5))

# Düsenjet: breites Fauchen, darüber heulende Turbine
jet = mix(
    loop_noise(1400, 0.8),
    loop_noise(5000, 0.25, 2000),
    sine(2300.0, 0.05),
    sine(3450.0, 0.025),
    lowpass(loop_noise(160, 0.5), 200))
save("engine_jet", soft(jet, 1.2))

# Propeller (Bomber): tiefe, schwebende Kolbenmotoren, zwei leicht verstimmte Takte
prop = mix(
    lowpass(firing(36.0, 6.0, 0.8, 0.2), 450, 2),
    lowpass(firing(37.5, 6.0, 0.6, 0.2), 450, 2),
    sine(72.0, 0.15),
    loop_noise(900, 0.18))
save("engine_prop", soft(prop, 1.4))

# Drohne: hohes, surrendes Summen kleiner Elektromotoren
drone = mix(
    sine(240.0, 0.5), sine(480.0, 0.25), sine(247.5, 0.35), sine(720.0, 0.1),
    loop_noise(3000, 0.12, 900))
save("engine_drone", soft(drone, 1.3))
