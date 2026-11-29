"""Musik synthetisieren: je Fraktion ein eigener Stil, je Spiellage ein eigenes Stück.

  Westbund       kühl, elektronisch, präzise: Flächen, Arpeggios, Drumcomputer, FM-Glocke
  Rote Allianz   schwer: Blechbläser, Männerchor, Marschtrommel, Pauken, Becken
  Schattenfront  rau, perkussiv: verzerrte Gitarre, Handtrommeln, Schrott, Bordun

Je Fraktion: <f>_menu, <f>_build (ruhiger Aufbau), <f>_combat (Gefecht), <f>_brief (Einsatzbesprechung),
<f>_victory und <f>_defeat (kurze Abschlüsse ohne Schleife). Dazu campaign (Kampagnenmenü, fraktionslos).
Aufbau und Gefecht einer Fraktion teilen Tonart, Tempo, Akkordfolge und Länge: Das Spiel überblendet
an derselben Taktstelle, das Gefecht klingt dadurch wie eine Verstärkung des Aufbaus.

Alles entsteht hier: eigene Melodien (ein gemeinsames Leitmotiv „Das Licht“ zieht sich durch alle drei
Fraktionen und die Kampagne, so wie die Geschichte), eigene Klangerzeugung, keine Samples, keine fremden Stücke.

Aufruf (Blender bringt numpy und einen OGG-Vorbis-Encoder mit):
  blender -b --factory-startup -P tools/audio/make_music.py                     alle Stücke
  blender -b --factory-startup -P tools/audio/make_music.py -- west_build red_menu   nur diese
Ohne Blender genügt ein Python mit numpy; dann entstehen WAV-Dateien statt OGG.
Ergebnis: audio/music/<name>.ogg, 44,1 kHz, Stereo. Schleifen sind auf das Sample genau so lang wie
ihre Takte, der Nachhall des Endes läuft in den Anfang hinein (nahtlos).
"""
import math, os, sys, time, wave, zlib
import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "audio", "music")
TAU = 2.0 * np.pi
rng = np.random.default_rng(1)


# ================================================================ Grundbausteine

def hz(m):
    return 440.0 * 2.0 ** ((float(m) - 69.0) / 12.0)


def ns(sec):
    return max(1, int(round(sec * SR)))


def tt(n):
    return np.arange(n) / SR


def adsr(dur, a=0.005, d=0.2, s=0.7, r=0.1, n=None):
    """Hüllkurve: dur = gehaltene Dauer, danach Ausklang r (Länge dur + r, mit n auf n Samples gebracht)."""
    ng, nr = ns(dur), ns(r)
    t = tt(ng + nr)
    e = np.where(t < a, t / max(a, 1e-4), s + (1.0 - s) * np.exp(-np.maximum(t - a, 0) / max(d, 1e-4)))
    e[ng:] = e[ng - 1] * np.exp(-tt(nr) / max(r / 5.0, 1e-4))
    if n is not None:
        e = e[:n] if len(e) >= n else np.concatenate([e, np.zeros(n - len(e))])
    return e


def _phase(freq, n, ph0=None):
    f = np.full(n, float(freq)) if np.ndim(freq) == 0 else np.asarray(freq, float)[:n]
    dt = f / SR
    ph = (np.cumsum(dt) + (rng.random() if ph0 is None else ph0)) % 1.0
    return ph, dt


def _blep(ph, dt):
    y = np.zeros_like(ph)
    m = ph < dt
    x = ph[m] / dt[m]
    y[m] = x + x - x * x - 1.0
    m = ph > 1.0 - dt
    x = (ph[m] - 1.0) / dt[m]
    y[m] = x * x + x + x + 1.0
    return y


def saw(freq, n, ph0=None):
    ph, dt = _phase(freq, n, ph0)
    return 2.0 * ph - 1.0 - _blep(ph, dt)


def square(freq, n, ph0=None):
    ph, dt = _phase(freq, n, ph0)
    p2 = (ph + 0.5) % 1.0
    return 0.5 * ((2.0 * ph - 1.0 - _blep(ph, dt)) - (2.0 * p2 - 1.0 - _blep(p2, dt)))


def sine(freq, n, ph0=0.0):
    ph, _ = _phase(freq, n, ph0)
    return np.sin(TAU * ph)


def noise(n):
    return rng.uniform(-1.0, 1.0, n)


def _fastlen(n):
    m = 1
    while m < n:
        m <<= 1
    m3 = 3 * (m >> 2)
    return m3 if m3 >= n else m


def filt(x, lp=None, hp=None, order=2, peaks=()):
    """Statischer Filter im Frequenzbereich (Butterworth-Betrag, phasenfrei); peaks = [(Hz, Verstärkung, Breite in Oktaven)]."""
    n = x.shape[-1]
    N = _fastlen(n + 512)
    f = np.fft.rfftfreq(N, 1.0 / SR)
    H = np.ones_like(f)
    if lp:
        H /= np.sqrt(1.0 + (f / lp) ** (2 * order))
    if hp:
        H /= np.sqrt(1.0 + (hp / np.maximum(f, 1.0)) ** (2 * order))
    for fc, g, w in peaks:
        H *= 1.0 + g * np.exp(-(np.log2(np.maximum(f, 1.0) / fc) / w) ** 2)
    return np.fft.irfft(np.fft.rfft(x, N) * H, N)[..., :n]


def tv_lowpass(x, cut, order=2):
    """Zeitlich veränderlicher Tiefpass (Kurzzeit-FFT, 75 % Überlappung); cut = Grenzfrequenz je Sample."""
    W, hop = 2048, 512
    n = len(x)
    pad = np.concatenate([np.zeros(W), x, np.zeros(W)])
    F = (len(pad) - W) // hop + 1
    idx = np.arange(W)[None, :] + hop * np.arange(F)[:, None]
    win = np.sqrt(0.5 - 0.5 * np.cos(TAU * np.arange(W) / W))
    X = np.fft.rfft(pad[idx] * win, axis=1)
    centre = np.clip(hop * np.arange(F) + W // 2 - W, 0, n - 1)
    fc = np.asarray(cut, float)[centre]
    f = np.fft.rfftfreq(W, 1.0 / SR)
    H = 1.0 / np.sqrt(1.0 + (f[None, :] / fc[:, None]) ** (2 * order))
    Y = np.fft.irfft(X * H, W, axis=1) * win
    out = np.bincount(idx.ravel(), weights=Y.ravel(), minlength=len(pad))
    return out[W:W + n] / 1.5


def pan2(x, pan):
    a = (np.clip(pan, -1.0, 1.0) + 1.0) * np.pi / 4.0
    return np.stack([x * np.cos(a), x * np.sin(a)])


def norm(x, peak=1.0):
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 1e-9 else x


def drift(n, rate=5.0, depth=0.003):
    """Langsames Zufallsschwanken (für Stimmen, Bläser)."""
    k = max(4, int(n / SR * rate) + 3)
    pts = rng.normal(0.0, depth, k)
    return np.interp(np.linspace(0, k - 1, n), np.arange(k), pts)


# ================================================================ Raum und Summe

def make_ir(sec=2.2, tone=0.5, seed=7, pre=0.014):
    r = np.random.default_rng(seed)
    n = ns(sec)
    t = tt(n)
    chans = []
    for ch in range(2):
        bright = r.standard_normal(n) * np.exp(-6.9 * t / (sec * 0.25))
        dark = filt(r.standard_normal(n), lp=1200 + 3500 * tone) * np.exp(-6.9 * t / sec)
        ir = 0.5 * tone * bright + dark
        ir *= np.minimum(1.0, t / 0.006)
        for d, g in ((0.009, 0.8), (0.017, 0.6), (0.023, 0.5), (0.031, 0.4), (0.043, 0.3)):
            ir[ns(d + ch * 0.0031)] += g * (2 * (r.random() > 0.5) - 1) * 6.0
        chans.append(np.concatenate([np.zeros(ns(pre)), ir]))
    ir = np.stack(chans)
    return ir / np.sqrt((ir ** 2).sum() / 2.0)


def convolve(x, ir):
    n = x.shape[1] + ir.shape[1] - 1
    N = _fastlen(n)
    return np.fft.irfft(np.fft.rfft(x, N) * np.fft.rfft(ir, N), N)[:, :n]


def _movavg(v, win, wrap):
    """Gleitender Mittelwert, zentriert; bei Schleifen läuft das Fenster über das Ende in den Anfang."""
    w = max(2, ns(win))
    h = w // 2
    if wrap:
        p = np.concatenate([v[-h:], v, v[:w - h]])
    else:
        p = np.concatenate([np.full(h, v[0]), v, np.full(w - h, v[-1])])
    c = np.concatenate([[0.0], np.cumsum(p)])
    return (c[w:w + len(v)] - c[:len(v)]) / w


def loudness(x):
    """Gegatete Lautheit in dB (Gewichtung und Blöcke nach dem Vorbild von LUFS); stille Stellen zählen nicht."""
    n = x.shape[-1]
    N = _fastlen(n + 512)
    f = np.fft.rfftfreq(N, 1.0 / SR)
    H = 1.0 / np.sqrt(1.0 + (60.0 / np.maximum(f, 1.0)) ** 4) * (1.0 + 0.58 * f / (f + 1700.0))
    y = np.fft.irfft(np.fft.rfft(x, N) * H, N)[..., :n]
    pw = (y ** 2).reshape(-1, n).mean(axis=0)
    B = ns(0.4)
    k = max(1, n // B)
    blocks = pw[:k * B].reshape(k, -1).mean(axis=1)
    blocks = blocks[blocks > 1e-7]
    if len(blocks) == 0:
        return -99.0
    blocks = blocks[blocks > blocks.mean() * 0.1]
    return 10.0 * np.log10(blocks.mean())


class Song:
    """Ein Stück: Spuren (Busse) mit Effekten, Raumhall, Summenkompressor, Lautheit."""

    def __init__(self, name, bpm, bars, beats=4, loop=True, level=-18.0, tail=6.0, room=(2.2, 0.5)):
        global rng
        rng = np.random.default_rng(zlib.crc32(name.encode()))
        self.name, self.bpm, self.bars, self.beats, self.loop, self.level = name, bpm, bars, beats, loop, level
        self.beat = 60.0 / bpm
        self.L = ns(bars * beats * self.beat)
        self.N = self.L if loop else self.L + ns(tail)
        self.bus, self.cfg, self.kicks = {}, {}, []
        self.ir = make_ir(*room, seed=zlib.crc32(name.encode()) % 1000)

    def at(self, bar, beat=0.0):
        return (bar * self.beats + beat) * self.beat

    def fx(self, bus, **kw):
        self.cfg[bus] = kw

    def add(self, bus, sig, t, pan=0.0, gain=1.0):
        if sig.ndim == 1:
            sig = pan2(sig, pan)
        buf = self.bus.setdefault(bus, np.zeros((2, self.N)))
        i = int(round(t * SR))
        n = sig.shape[1]
        if self.loop:
            i %= self.L
            j = 0
            while j < n:
                k = min(n - j, self.L - i)
                buf[:, i:i + k] += gain * sig[:, j:j + k]
                j += k
                i = 0
        else:
            if i < 0:
                sig, i = sig[:, -i:], 0
            if i >= self.N:
                return
            k = min(sig.shape[1], self.N - i)
            buf[:, i:i + k] += gain * sig[:, :k]

    def _shift(self, x, d):
        if self.loop:
            return np.roll(x, d, axis=-1)
        y = np.zeros_like(x)
        y[..., d:] = x[..., :x.shape[-1] - d]
        return y

    def _pump(self, depth, rel):
        env = np.ones(self.N)
        seg = 1.0 - depth * np.exp(-tt(ns(rel * 4)) / rel)
        att = np.linspace(1.0, 1.0 - depth, ns(0.004))
        for tk in self.kicks:
            i = int(round(tk * SR)) - len(att)
            full = np.concatenate([att, seg])
            idx = (np.arange(len(full)) + i) % self.N if self.loop else np.arange(len(full)) + i
            ok = (idx >= 0) & (idx < self.N)
            env[idx[ok]] = np.minimum(env[idx[ok]], full[ok])
        return env

    def render(self):
        dry = np.zeros((2, self.N))
        send = np.zeros((2, self.N))
        report = []
        for name, x in self.bus.items():
            c = self.cfg.get(name, {})
            if c.get("drive"):
                ref = np.percentile(np.abs(x), 99.7) + 1e-9
                x = np.tanh(c["drive"] * x / ref) / np.tanh(c["drive"])
            if c.get("lp") or c.get("hp") or c.get("peaks"):
                x = filt(x, lp=c.get("lp"), hp=c.get("hp"), order=c.get("order", 2), peaks=c.get("peaks", ()))
            if c.get("pump") and self.kicks:
                x = x * self._pump(*c["pump"])[None, :]
            if c.get("delay"):
                d, fb, mix = c["delay"]
                mono = x.mean(axis=0)
                echo = np.zeros_like(x)
                for k in range(1, 7):
                    e = self._shift(mono, ns(d * k)) * (fb ** (k - 1))
                    echo[k % 2] += e
                    echo[(k + 1) % 2] += 0.3 * e
                x = x + mix * filt(echo, lp=4500, hp=200)
            if c.get("width") is not None:
                mid, side = x.mean(axis=0), (x[0] - x[1]) * 0.5
                side *= c["width"]
                x = np.stack([mid + side, mid - side])
            if "lvl" in c:
                x = x * 10 ** ((c["lvl"] - loudness(x)) / 20.0)
            else:
                x = x * c.get("gain", 1.0)
            report.append("%s %.1f" % (name, loudness(x)))
            dry += x
            send += x * c.get("rev", 0.2)
        wet = convolve(send, self.ir)
        out = np.zeros((2, max(self.N, wet.shape[1])))
        out[:, :self.N] += dry
        out[:, :wet.shape[1]] += wet
        if self.loop:
            folded = out[:, :self.L].copy()
            j = self.L
            while j < out.shape[1]:
                k = min(self.L, out.shape[1] - j)
                folded[:, :k] += out[:, j:j + k]
                j += k
            out = folded
        else:
            out = out[:, :self.N]
        out -= out.mean(axis=1, keepdims=True)
        # Summe: sanfter Kompressor, dann Lautheit, dann weiche Spitzenbegrenzung
        out *= 10 ** ((self.level - loudness(out)) / 20.0)
        lvl = np.sqrt(_movavg(np.max(out ** 2, axis=0), 0.03, self.loop)) + 1e-9
        db = 20 * np.log10(lvl)
        thr = self.level + 7.0
        gr = np.maximum(0.0, db - thr) * (1.0 - 1.0 / 2.5)
        gr = _movavg(gr, 0.12, self.loop)
        out *= 10 ** (-gr / 20.0)
        out *= 10 ** ((self.level - loudness(out)) / 20.0)
        a = np.abs(out)
        knee = 0.66   # Obergrenze knapp 0,89 (-1 dB): Platz für das Überschwingen der OGG-Kodierung
        over = a > knee
        out[over] = np.sign(out[over]) * (knee + 0.23 * np.tanh((a[over] - knee) / 0.23))
        if not self.loop:
            fade = ns(0.6)
            out[:, -fade:] *= np.linspace(1.0, 0.0, fade) ** 2
        print("  Spuren (dB): " + ", ".join(report))
        return out


def write(name, data):
    os.makedirs(OUT, exist_ok=True)
    data = np.ascontiguousarray(data.T.astype(np.float32))
    try:
        import aud
        path = os.path.join(OUT, name + ".ogg")
        aud.Sound.buffer(data, SR).write(path, rate=SR, channels=aud.CHANNELS_STEREO, format=aud.FORMAT_S16,
                                         container=aud.CONTAINER_OGG, codec=aud.CODEC_VORBIS, bitrate=128000)
    except ImportError:
        path = os.path.join(OUT, name + ".wav")
        pcm = (np.clip(data, -1, 1) * 32767).astype("<i2")
        with wave.open(path, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
    return path


# ================================================================ Instrumente: elektronisch (Westbund)

def e_pad(notes, dur, cut=1600, voices=3, det=0.09, a=0.9, r=1.8, vib=0.0):
    n = ns(dur + r)
    t = tt(n)
    sig = np.zeros((2, n))
    for m in notes:
        for v in range(voices):
            d = (v - (voices - 1) / 2.0) * det
            f = hz(m + d) * (1.0 + 0.0015 * np.sin(TAU * (0.21 + 0.13 * v) * t + v) + vib * np.sin(TAU * 5.3 * t + v))
            p = ((v / (voices - 1)) * 2 - 1) * 0.75 if voices > 1 else 0.0
            sig += pan2(saw(f, n), p)
    sig = filt(sig, lp=cut, order=2) * adsr(dur, a=a, d=1.2, s=0.85, r=r, n=n)[None, :]
    return norm(sig, 0.8)


def e_pluck(m, dur, bright=3200, dark=500, fdec=0.10, adec=0.32):
    n = ns(dur + adec * 2.5)
    t = tt(n)
    f = hz(m)
    x = 0.75 * saw(f, n) + 0.5 * square(f * 1.003, n)
    b, d = filt(x, lp=bright), filt(x, lp=dark)
    y = d + np.exp(-t / fdec) * (b - d)
    env = np.minimum(1.0, t / 0.0015) * np.exp(-t / adec) * np.where(t > dur, np.exp(-(t - dur) / 0.04), 1.0)
    return norm(y * env)


def e_bass(m, dur, cut=420, sub=0.7, fdec=0.06):
    n = ns(dur + 0.06)
    t = tt(n)
    f = hz(m)
    x = saw(f, n)
    b, d = filt(x, lp=cut * 2.5), filt(x, lp=cut)
    y = d + np.exp(-t / fdec) * (b - d)
    y = 0.6 * y + sub * sine(f, n)
    return norm(y * adsr(dur, a=0.003, d=0.12, s=0.85, r=0.05, n=n))


def e_kick(punch=1.0, dec=0.32):
    n = ns(0.55)
    t = tt(n)
    f = 44.0 + 120.0 * np.exp(-t / 0.032) + 60.0 * np.exp(-t / 0.005)
    x = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / dec)
    click = filt(noise(n), hp=2500) * np.exp(-t / 0.0025) * 0.35 * punch
    return norm(np.tanh(1.6 * (x + click)))


def e_clap():
    n = ns(0.4)
    t = tt(n)
    nz = filt(noise(n), lp=6000, hp=850, peaks=[(1400, 2.0, 0.5)])
    env = np.zeros(n)
    for o in (0.0, 0.009, 0.018, 0.029):
        env += np.where(t >= o, np.exp(-(t - o) / 0.006), 0.0)
    env += np.where(t >= 0.029, 0.7 * np.exp(-(t - 0.029) / 0.11), 0.0)
    return norm(nz * env)


def e_hat(open_=False):
    n = ns(0.6 if open_ else 0.09)
    t = tt(n)
    metal = sum(square(f, n) for f in (205.3, 304.4, 369.6, 522.7, 540.0, 800.0))
    x = filt(0.6 * metal / 6.0 + 0.5 * noise(n), hp=7000, peaks=[(10000, 1.0, 0.6)])
    return norm(x * np.exp(-t / (0.2 if open_ else 0.022)))


def e_snare():
    n = ns(0.3)
    t = tt(n)
    tone = np.sin(TAU * 190 * t) * np.exp(-t / 0.04)
    nz = filt(noise(n), hp=1500, lp=9000) * np.exp(-t / 0.08)
    return norm(0.5 * tone + nz)


def fm_bell(m, dur=1.0, idx=2.2, ratio=3.5, dec=1.4):
    n = ns(dur + dec * 2.0)
    t = tt(n)
    f = hz(m)
    I = idx * np.exp(-t / (dec * 0.35))
    x = np.sin(TAU * f * t + I * np.sin(TAU * f * ratio * t)) + 0.3 * np.sin(TAU * f * 2.0 * t) * np.exp(-t / 0.4)
    return norm(x * np.minimum(1.0, t / 0.002) * np.exp(-t / dec))


def e_lead(m, dur, cut=2600, vib=0.0045, glide_from=None):
    n = ns(dur + 0.3)
    t = tt(n)
    f0 = hz(m)
    f = np.full(n, f0)
    if glide_from is not None:
        f = f0 * (hz(glide_from) / f0) ** np.exp(-t / 0.03)
    f = f * (1.0 + vib * np.sin(TAU * 5.4 * t) * np.clip((t - 0.15) / 0.3, 0, 1))
    x = saw(f, n) + 0.7 * saw(f * 1.0045, n) + 0.4 * square(f * 0.5, n)
    return norm(filt(x, lp=cut) * adsr(dur, 0.012, 0.3, 0.75, 0.25, n=n))


def riser(sec, f0=250.0, f1=9000.0):
    n = ns(sec)
    t = tt(n)
    cut = f0 * (f1 / f0) ** (t / sec)
    y = tv_lowpass(noise(n), cut) * (t / sec) ** 2.2
    return norm(y)


def e_crash(dec=1.6):
    n = ns(dec * 1.8)
    t = tt(n)
    x = filt(noise(n), hp=3500) * np.exp(-t / dec) + filt(noise(n), hp=7000) * np.exp(-t / 0.06)
    return norm(x)


def drone(m, dur, cut=380, a=2.0, r=2.5, trem=0.25):
    n = ns(dur + r)
    t = tt(n)
    f = hz(m)
    x = saw(f * (1 + drift(n, 1.0, 0.0015)), n) + 0.6 * saw(f * 2.003, n) + 0.8 * sine(f * 0.5, n)
    x = filt(x, lp=cut) * (1.0 - trem * 0.5 * (1 - np.cos(TAU * 0.17 * t)))
    return norm(x * adsr(dur, a=a, d=2.0, s=0.9, r=r, n=n))


def sweep_down(sec, f0=320.0, f1=28.0):
    n = ns(sec)
    t = tt(n)
    f = f0 * (f1 / f0) ** (t / sec)
    x = np.sin(TAU * np.cumsum(f) / SR) + 0.3 * saw(f * 1.01, n)
    return norm(filt(x, lp=1500) * (1 - t / sec) ** 1.5)


# ================================================================ Instrumente: Orchester (Rote Allianz)

def brass(m, dur, vel=0.8, players=3, det=7.0, bright=1.0, a=None):
    f0 = hz(m)
    K = int(min(22, 7500.0 / f0))
    n = ns(dur + 0.35)
    t = tt(n)
    k = np.arange(1, K + 1)[:, None]
    p_peak = 1.3 + (1.0 - vel) * 0.9 - (bright - 1.0) * 0.5
    p = np.where(t < 0.08, 3.4 + (p_peak - 3.4) * t / 0.08, p_peak + 0.35 * (1 - np.exp(-np.maximum(t - 0.08, 0) / 0.3)))
    amps = np.exp(-p[None, :] * np.log(k))
    out = np.zeros((2, n))
    for j in range(players):
        cents = (j - (players - 1) / 2.0) * det + rng.normal(0, 1.5)
        scoop = -0.018 * np.exp(-t / 0.03)
        vib = 0.0035 * np.sin(TAU * (4.8 + rng.random() * 0.7) * t + rng.random() * 6) * np.clip((t - 0.3) / 0.3, 0, 1)
        f = f0 * 2 ** (cents / 1200.0) * (1 + scoop + vib + drift(n, 3.0, 0.0012))
        ph = TAU * np.cumsum(f) / SR
        x = (amps * np.sin(k * ph[None, :])).sum(axis=0)
        off = ns(rng.random() * 0.012)
        x = np.concatenate([np.zeros(off), x[:n - off]])
        pp = ((j / (players - 1)) * 2 - 1) * 0.45 if players > 1 else 0.0
        out += pan2(x, pp)
    att = a if a is not None else 0.035 + 0.04 * (1.0 - vel)
    env = adsr(dur, a=att, d=0.35, s=0.78, r=0.22, n=n)
    breath = filt(noise(n), lp=3500, hp=900) * 0.03
    out = (out + breath[None, :]) * env[None, :]
    return norm(out, 0.35 + 0.65 * vel)


VOWELS = {  # Formanten (Hz, Gewicht, Breite); breit genug, dass kein einzelner Oberton herauspfeift
    "a": [(700, 1.0, 170), (1150, 0.55, 210), (2600, 0.16, 420), (3300, 0.06, 480)],
    "o": [(460, 1.0, 150), (820, 0.5, 190), (2800, 0.07, 450)],
    "u": [(330, 1.0, 130), (720, 0.22, 170), (2500, 0.04, 450)],
    "m": [(260, 1.0, 120), (1000, 0.05, 300)],
}


def choir(m, dur, vowel="a", voices=3, vel=0.7, a=0.35, r=0.7):
    f0 = hz(m)
    n = ns(dur + r)
    t = tt(n)
    kk = np.arange(1, int(5200 / f0) + 1)
    fk = kk * f0
    W = sum(g * np.exp(-((fk - F) / bw) ** 2) for F, g, bw in VOWELS[vowel]) + 0.03 / kk
    keep = W > 0.015
    kk, W = kk[keep], W[keep]
    out = np.zeros((2, n))
    for v in range(voices):
        cents = rng.normal(0, 6)
        vib = 0.0055 * np.sin(TAU * (5.0 + rng.random() * 0.9) * t + rng.random() * 6) * np.clip(t / 0.7, 0, 1)
        f = f0 * 2 ** (cents / 1200.0) * (1 + vib + drift(n, 4.0, 0.002))
        ph = TAU * np.cumsum(f) / SR
        x = np.zeros(n)
        for kv, wv in zip(kk, W):
            x += wv * np.sin(kv * ph + rng.random() * TAU)
        off = ns(rng.random() * 0.05)
        x = np.concatenate([np.zeros(off), x[:n - off]])
        out += pan2(x, rng.uniform(-0.6, 0.6))
    F1 = VOWELS[vowel][0][0]
    breath = filt(noise(n), lp=4000, hp=300, peaks=[(F1, 3.0, 0.4), (VOWELS[vowel][1][0], 2.0, 0.4)]) * 0.05
    out = (out + breath[None, :]) * adsr(dur, a=a, d=0.6, s=0.9, r=r, n=n)[None, :]
    return norm(out, 0.3 + 0.7 * vel)


def timpani(m, vel=0.8, dec=1.5):
    f = hz(m)
    n = ns(dec * 2.6)
    t = tt(n)
    g = 1.0 + 0.02 * np.exp(-t / 0.07)
    x = np.zeros(n)
    for r, a, d in ((1.0, 1.0, 1.0), (1.504, 0.55, 0.7), (1.742, 0.35, 0.5), (2.0, 0.25, 0.45), (2.245, 0.15, 0.35), (2.494, 0.1, 0.3)):
        x += a * np.sin(TAU * np.cumsum(f * r * g) / SR) * np.exp(-t / (dec * d))
    mallet = filt(noise(n), lp=900 + 900 * vel) * np.exp(-t / 0.012) * 0.7
    return norm(x + mallet, vel)


def timp_roll(m, sec, v0, v1, rate=14.0):
    n = ns(sec + 3.0)
    out = np.zeros(n)
    k = int(sec * rate)
    for i in range(k):
        v = v0 + (v1 - v0) * i / max(1, k - 1)
        h = timpani(m, v * rng.uniform(0.85, 1.0), dec=1.2) * 0.5
        j = ns(i / rate + rng.normal(0, 0.004)) if i else 0
        out[j:j + len(h)] += h[:n - j]
    return out


def snare_m(vel=0.8):
    n = ns(0.5)
    t = tt(n)
    head = (np.sin(TAU * 185 * t) * 0.7 + np.sin(TAU * 332 * t) * 0.3) * np.exp(-t / 0.045)
    wires = filt(noise(n), hp=1700, lp=9500, peaks=[(4200, 1.0, 0.5)]) * np.exp(-t / (0.09 + 0.05 * vel))
    crack = filt(noise(n), hp=3000) * np.exp(-t / 0.004)
    return norm(0.55 * head + 0.9 * wires + 0.5 * crack, vel)


def snare_roll(sec, v0, v1, rate=26.0):
    n = ns(sec + 0.5)
    out = np.zeros(n)
    k = max(1, int(sec * rate))
    for i in range(k):
        v = (v0 + (v1 - v0) * i / max(1, k - 1)) * rng.uniform(0.8, 1.0)
        h = snare_m(v) * 0.6
        j = ns(i / rate + rng.normal(0, 0.002)) if i else 0
        out[j:j + len(h)] += h[:n - j]
    return out


def bass_drum(vel=0.8):
    n = ns(0.9)
    t = tt(n)
    f = 52.0 + 30.0 * np.exp(-t / 0.05)
    x = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / 0.42) + filt(noise(n), lp=220) * np.exp(-t / 0.06) * 0.8
    return norm(x, vel)


def cymbal(dec=2.4, vel=0.8):
    n = ns(dec * 1.7)
    t = tt(n)
    x = np.zeros(n)
    for i in range(36):
        f = 300.0 * (30.0 ** rng.random())
        x += np.sin(TAU * f * t + rng.random() * 6) * np.exp(-t / (dec * rng.uniform(0.2, 1.0))) / (1 + f / 3000)
    x = filt(x, hp=500) * 0.25 + filt(noise(n), hp=3200) * np.exp(-t / dec) + filt(noise(n), hp=5000) * np.exp(-t / 0.05)
    return norm(x * np.minimum(1.0, t / 0.003), vel)


def strings(notes, dur, cut=1500, a=1.0, r=1.5):
    return e_pad(notes, dur, cut=cut, voices=4, det=0.06, a=a, r=r, vib=0.0035)


# ================================================================ Instrumente: Gitarre und Trommeln (Schattenfront)

def ks(m, dur, bright=0.6, t60=2.5, mute=False, pick=0.27):
    """Gezupfte Saite (Karplus-Strong, blockweise), danach auf die genaue Tonhöhe nachgestimmt."""
    f = hz(m)
    N = int(SR / f)
    n = ns(dur + (0.15 if mute else 0.35))
    exc = noise(N)
    for _ in range(int((1.0 - bright) * 6)):
        exc = 0.5 * (exc + np.roll(exc, 1))
    exc = exc - np.roll(exc, max(1, int(pick * N)))
    g = 0.001 ** (1.0 / (max(0.05, (0.18 if mute else t60)) * f))
    y = np.zeros(n + N)
    y[:N] = exc
    k = N
    while k < n:
        e = min(k + N, n)
        idx = np.arange(k, e)
        y[k:e] = g * (0.5 * y[idx - N] + 0.5 * y[idx - N - 1])
        k = e
    y = y[:n]
    ratio = f * (N + 0.5) / SR
    pos = np.arange(int(n / ratio)) * ratio
    y = np.interp(pos, np.arange(n), y)
    t = tt(len(y))
    y *= np.where(t > dur, np.exp(-(t - dur) / 0.05), 1.0)
    if mute:
        y = filt(y, lp=1400)
    return norm(y)


def power_chord(root, dur, mute=False, bright=0.7, strum=0.006, fifth=7):
    parts = [ks(root, dur, bright, mute=mute), ks(root + fifth, dur, bright, mute=mute), ks(root + 12, dur, bright * 0.9, mute=mute)]
    n = max(len(p) for p in parts) + ns(strum * 3)
    out = np.zeros(n)
    for i, p in enumerate(parts):
        j = ns(strum * i)
        out[j:j + len(p)] += p * (1.0 - 0.15 * i)
    return norm(out)


def fuzz_lead(m, dur, glide_from=None, vib=0.007):
    n = ns(dur + 0.25)
    t = tt(n)
    f0 = hz(m)
    f = np.full(n, f0)
    if glide_from is not None:
        f = f0 * (hz(glide_from) / f0) ** np.exp(-t / 0.06)
    f = f * (1 + vib * np.sin(TAU * 5.6 * t) * np.clip((t - 0.25) / 0.4, 0, 1))
    x = saw(f, n) + 0.5 * square(f * 1.002, n)
    pickn = ks(m, 0.08, 0.9)
    x[:len(pickn)] += 0.6 * pickn[:n]
    return norm(x * adsr(dur, 0.01, 0.4, 0.8, 0.2, n=n))


def doum(vel=0.8):
    n = ns(0.7)
    t = tt(n)
    f = 72.0 + 48.0 * np.exp(-t / 0.035)
    x = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / 0.3) + filt(noise(n), lp=500) * np.exp(-t / 0.025) * 0.5
    return norm(x, vel)


def tek(vel=0.7):
    n = ns(0.18)
    t = tt(n)
    x = np.sin(TAU * 690 * t) * np.exp(-t / 0.028) * 0.6 + filt(noise(n), hp=1600, lp=9000) * np.exp(-t / 0.016)
    return norm(x, vel)


def frame_drum(vel=0.8):
    n = ns(1.0)
    t = tt(n)
    x = sum(a * np.sin(TAU * 64.0 * r * t) * np.exp(-t / d) for r, a, d in ((1.0, 1.0, 0.45), (1.59, 0.5, 0.25), (2.14, 0.3, 0.15), (2.65, 0.2, 0.1)))
    x = x + filt(noise(n), lp=800, hp=100) * np.exp(-t / 0.03) * 0.5
    return norm(x, vel)


def metal_hit(f0=420.0, vel=0.7, dec=0.5):
    n = ns(dec * 3.0)
    t = tt(n)
    x = np.zeros(n)
    for i, r in enumerate((1.0, 2.32, 4.25, 6.63, 9.38, 13.1)):
        x += np.sin(TAU * f0 * r * rng.uniform(0.97, 1.03) * t) * np.exp(-t / (dec / (1 + 0.6 * i))) / (1 + i)
    x = x + filt(noise(n), hp=2500) * np.exp(-t / 0.01) * 0.8
    return norm(x, vel)


def shaker(vel=0.5):
    n = ns(0.14)
    t = tt(n)
    env = (t / 0.025) * np.exp(1.0 - t / 0.025)
    return norm(filt(noise(n), hp=5500) * env, vel)


def stomp(vel=0.9):
    n = ns(0.5)
    t = tt(n)
    f = 48.0 + 40.0 * np.exp(-t / 0.03)
    x = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / 0.2) + filt(noise(n), lp=300) * np.exp(-t / 0.04)
    return norm(np.tanh(1.5 * x), vel)


def hand_clap(vel=0.7):
    n = ns(0.25)
    t = tt(n)
    env = sum(np.where(t >= o, np.exp(-(t - o) / 0.008), 0.0) for o in (0.0, 0.011, 0.021))
    return norm(filt(noise(n), lp=3500, hp=700) * env, vel)


# ================================================================ Instrumente: Klavier (Kampagne)

def piano(m, dur, vel=0.7):
    f = hz(m)
    n = ns(min(dur, 5.0) + 1.0)
    t = tt(n)
    B = 0.0004
    x = np.zeros(n)
    for k in range(1, int(min(14, 7000 / f)) + 1):
        fk = k * f * math.sqrt(1 + B * k * k)
        dec = 3.2 / (1 + 0.4 * k) * (261.0 / f) ** 0.4
        a = (1.0 / k) ** (1.3 - 0.5 * vel)
        for c in (-0.7, 0.7):
            x += 0.5 * a * np.sin(TAU * fk * 2 ** (c / 1200) * t + rng.random() * 6) * np.exp(-t / dec)
    x += filt(noise(n), lp=2500) * np.exp(-t / 0.006) * 0.1
    x *= np.where(t > dur, np.exp(-(t - dur) / 0.15), 1.0) * np.minimum(1.0, t / 0.002)
    return norm(x, 0.3 + 0.7 * vel)


# ================================================================ Satzhilfen

# Leitmotiv „Das Licht“: (Halbtöne über dem Grundton, Dauer in Schlägen); eigene Erfindung für Stahlfront.
MOTIF = [(0, 1.0), (7, 1.5), (5, 0.5), (3, 1.0), (2, 1.0), (3, 2.0), (-2, 1.0), (0, 3.0)]


def motif(tonic, phrygian=False):
    out, b = [], 0.0
    for st, d in MOTIF:
        if phrygian and st == 2:
            st = 1
        out.append((b, tonic + st, d))
        b += d
    return out


def chord_at(prog, bar):
    """prog: Liste von Akkordnamen je zwei Takte; „X|Y“ teilt die zwei Takte."""
    e = prog[(bar // 2) % len(prog)]
    if "|" in e:
        a, b = e.split("|")
        return a if bar % 2 == 0 else b
    return e


def spans(prog, bars):
    """Akkordwechsel als (Takt, Länge in Takten, Name)."""
    out = []
    for bar in range(bars):
        c = chord_at(prog, bar)
        if out and out[-1][2] == c and out[-1][0] + out[-1][1] == bar:
            out[-1] = (out[-1][0], out[-1][1] + 1, c)
        else:
            out.append((bar, 1, c))
    return out


def play_line(s, bus, line, start_bar, fn, tonic_shift=0, gain=1.0, pan=0.0, legato=0.95, **kw):
    for b, m, d in line:
        sig = fn(m + tonic_shift, d * s.beat * legato, **kw)
        s.add(bus, sig, s.at(start_bar, b), pan=pan, gain=gain)


# ================================================================ Westbund

W_CH = {
    "Dm9": (38, [57, 60, 64, 65, 69]), "Bbmaj7": (34, [58, 62, 65, 69]), "Gm9": (31, [55, 58, 62, 65, 69]),
    "Asus": (33, [57, 62, 64, 69]), "A": (33, [57, 61, 64, 69]), "C": (36, [55, 60, 62, 67]),
    "Fmaj7": (41, [57, 60, 64, 65]), "D": (38, [54, 57, 62, 66, 69]),
}
W_PROG = ["Dm9", "Bbmaj7", "Gm9", "Asus|A", "Dm9", "Bbmaj7", "Gm9", "Asus|A",
          "Bbmaj7", "C", "Fmaj7", "Asus|A", "Dm9", "Bbmaj7", "Gm9", "Asus|A"]
ARP = [0, 2, 4, 1, 3, 5, 2, 4, 0, 3, 5, 2, 4, 1, 3, 5]


def _arp_tones(pad):
    tones = sorted(pad)
    return tones + [x + 12 for x in tones[1:]]


def west_loop(mode):
    combat = mode == "combat"
    s = Song("west_" + mode, 120, 32, level=-14.0 if combat else -18.0, room=(2.4, 0.7))
    s.fx("pad", rev=0.45, lvl=(-11 if combat else -8), width=1.3)
    s.fx("arp", delay=(0.375, 0.38, 0.32), rev=0.3, lvl=(-10 if combat else -12))
    s.fx("bass", pump=(0.55 if combat else 0.25, 0.16), rev=0.02, lvl=(-8 if combat else -9))
    s.fx("kick", rev=0.05, lvl=(-6 if combat else -14))
    s.fx("clap", rev=0.25, lvl=-11)
    s.fx("hats", rev=0.12, lvl=(-15 if combat else -20))
    s.fx("lead", delay=(0.375, 0.3, 0.28), rev=0.35, lvl=-7)
    s.fx("bell", delay=(0.75, 0.35, 0.3), rev=0.5, lvl=-13)
    s.fx("fx", rev=0.5, lvl=(-14 if combat else -16))
    for bar, ln, name in spans(W_PROG, 32):
        bass, pad = W_CH[name]
        s.add("pad", e_pad(pad, ln * 4 * s.beat, cut=2600 if combat else 1300), s.at(bar))
        if not combat:
            s.add("bass", e_bass(bass + 12, ln * 4 * s.beat - 0.05, cut=260, sub=0.9), s.at(bar))
    for bar in range(32):
        bass, pad = W_CH[chord_at(W_PROG, bar)]
        tones = _arp_tones(pad)
        phrase = bar // 8
        if combat:
            br = 2400 + 3600 * (bar % 8) / 7.0
            for i in range(16):
                m = tones[ARP[i] % len(tones)] + 12
                s.add("arp", e_pluck(m, 0.11, bright=br, dark=700, adec=0.16), s.at(bar, i * 0.25), pan=0.35 if i % 2 else -0.35, gain=0.85 if i % 4 == 0 else 0.6)
            for i in range(8):
                m = bass + (12 if i % 2 else 0) + 12
                s.add("bass", e_bass(m, 0.21, cut=520), s.at(bar, i * 0.5 + 0.0))
            for b in range(4):
                s.add("kick", e_kick(), s.at(bar, b))
                s.kicks.append(s.at(bar, b))
            for b in (1, 3):
                s.add("clap", e_clap(), s.at(bar, b), pan=0.05)
            for i in range(16):
                v = (0.55, 0.25, 0.9, 0.3)[i % 4]
                s.add("hats", e_hat(), s.at(bar, i * 0.25), pan=0.3, gain=v)
            if phrase >= 1:
                for b in range(4):
                    s.add("hats", e_hat(True), s.at(bar, b + 0.5), pan=-0.25, gain=0.45)
            if bar % 8 == 7:
                for k in range(6):
                    s.add("clap", e_snare(), s.at(bar, 2.5 + k * 0.25), gain=0.35 + 0.1 * k)
                s.add("fx", riser(4 * s.beat), s.at(bar))
            if bar % 8 == 0:
                s.add("fx", e_crash(), s.at(bar), gain=1.4)
        else:
            for i in range(8):
                m = tones[ARP[i * 2] % len(tones)]
                s.add("arp", e_pluck(m, 0.2, bright=1700, dark=380, adec=0.28), s.at(bar, i * 0.5), pan=0.3 if i % 2 else -0.3, gain=0.8 if i % 4 == 0 else 0.55)
            if bar >= 8:
                for b in range(4):
                    s.add("hats", e_hat(), s.at(bar, b + 0.5), pan=0.3, gain=0.5)
            if bar >= 16:
                s.add("kick", e_kick(0.4, 0.25), s.at(bar))
                s.kicks.append(s.at(bar))
                for i in range(16):
                    if i % 4 != 2:
                        s.add("hats", e_hat(), s.at(bar, i * 0.25), pan=-0.3, gain=0.18)
            if bar % 4 == 1:
                s.add("bell", fm_bell(86 if bar % 8 == 1 else 81, 0.2, idx=1.2, dec=0.5), s.at(bar, 2.0), pan=0.5)
    if combat:
        play_line(s, "lead", motif(74), 24, e_lead, cut=3200)
        answer = [(0, 79, 2), (2, 77, 1), (3, 76, 1), (4, 74, 2), (6, 72, 1), (7, 69, 1), (8, 69, 1), (9, 73, 1), (10, 76, 2), (12, 73, 3)]
        play_line(s, "lead", answer, 28, e_lead, cut=3200)
        play_line(s, "bell", motif(86), 16, fm_bell, legato=0.6, gain=0.8)
    else:
        play_line(s, "bell", motif(74), 16, fm_bell, legato=0.8, dec=1.6)
        play_line(s, "bell", motif(74), 24, fm_bell, legato=0.8, dec=1.6, gain=0.8)
    return s


def west_menu():
    prog = ["Dm9", "Bbmaj7", "Fmaj7", "C", "Dm9", "Bbmaj7", "Fmaj7", "C",
            "Gm9", "Bbmaj7", "Dm9", "C", "Gm9", "Bbmaj7", "Asus|A", "Asus|A"]
    s = Song("west_menu", 100, 32, level=-16.0, room=(2.8, 0.7))
    s.fx("pad", rev=0.5, lvl=-8, width=1.35)
    s.fx("arp", delay=(0.45, 0.42, 0.35), rev=0.35, lvl=-12)
    s.fx("bass", pump=(0.35, 0.2), lvl=-10)
    s.fx("kick", lvl=-10, rev=0.06)
    s.fx("clap", lvl=-14, rev=0.35)
    s.fx("hats", lvl=-18, rev=0.15)
    s.fx("bell", delay=(0.6, 0.35, 0.3), rev=0.5, lvl=-9)
    s.fx("lead", delay=(0.45, 0.3, 0.3), rev=0.45, lvl=-8)
    for bar, ln, name in spans(prog, 32):
        bass, pad = W_CH[name]
        s.add("pad", e_pad(pad, ln * 4 * s.beat, cut=1700), s.at(bar))
        s.add("bass", e_bass(bass + 12, ln * 4 * s.beat - 0.05, cut=300, sub=0.9), s.at(bar))
    for bar in range(32):
        bass, pad = W_CH[chord_at(prog, bar)]
        tones = _arp_tones(pad)
        for i in range(8):
            s.add("arp", e_pluck(tones[ARP[i * 2 + 1] % len(tones)] + 12, 0.18, bright=2200, dark=450, adec=0.3), s.at(bar, i * 0.5), pan=0.4 if i % 2 else -0.4, gain=0.8 if i % 4 == 0 else 0.5)
        if 8 <= bar < 28:
            for b in (0, 2):
                s.add("kick", e_kick(0.7), s.at(bar, b))
                s.kicks.append(s.at(bar, b))
            s.add("clap", e_clap(), s.at(bar, 2))
            for i in range(8):
                s.add("hats", e_hat(i % 2 == 1 and bar >= 16), s.at(bar, i * 0.5), pan=0.25, gain=0.7 if i % 2 else 0.35)
    play_line(s, "bell", motif(74), 8, fm_bell, legato=0.8, dec=1.8)
    play_line(s, "bell", motif(79), 12, fm_bell, legato=0.8, dec=1.8, gain=0.8)
    play_line(s, "lead", motif(74), 16, e_lead, cut=2400)
    play_line(s, "lead", [(0, 77, 2), (2, 76, 1), (3, 74, 1), (4, 72, 3), (7, 74, 1), (8, 76, 4)], 20, e_lead, cut=2400)
    return s


def west_brief():
    s = Song("west_brief", 90, 16, level=-20.0, room=(3.0, 0.6))
    s.fx("pad", rev=0.5, lvl=-8, width=1.4)
    s.fx("drone", rev=0.3, lvl=-10)
    s.fx("bass", pump=(0.4, 0.22), lvl=-11)
    s.fx("hats", rev=0.2, lvl=-20)
    s.fx("bell", delay=(0.5, 0.4, 0.35), rev=0.55, lvl=-10)
    s.fx("ping", delay=(0.667, 0.5, 0.5), rev=0.6, lvl=-16)
    prog = ["Dm9", "Dm9", "Bbmaj7", "Bbmaj7", "Gm9", "Gm9", "Asus", "A"]
    s.add("drone", drone(26, 16 * 4 * s.beat - 2.0, cut=320, a=3.0), 0.0)
    for bar, ln, name in spans(prog, 16):
        s.add("pad", e_pad(W_CH[name][1], ln * 4 * s.beat, cut=1100, a=2.0), s.at(bar))
    for bar in range(16):
        bass = W_CH[chord_at(prog, bar)][0]
        for i in range(8):
            s.add("bass", e_bass(bass + 12, 0.18, cut=240, sub=1.0), s.at(bar, i * 0.5 + 0.5))
        s.kicks += [s.at(bar, b) for b in range(4)]
        for i in range(16):
            s.add("hats", e_hat(), s.at(bar, i * 0.25), pan=0.35 if i % 2 else -0.35, gain=0.8 if i % 4 == 0 else 0.3)
        if bar % 2 == 0:
            s.add("ping", fm_bell(93, 0.1, idx=0.8, ratio=2.0, dec=0.3), s.at(bar, 1.0), pan=0.6)
    play_line(s, "bell", motif(74), 8, fm_bell, legato=0.8, dec=1.6)
    return s


def west_victory():
    s = Song("west_victory", 120, 5, loop=False, level=-15.0, tail=5.0, room=(3.0, 0.8))
    s.fx("arp", delay=(0.375, 0.3, 0.25), rev=0.35, lvl=-9)
    s.fx("pad", rev=0.5, lvl=-7, width=1.4)
    s.fx("kick", lvl=-8)
    s.fx("bell", rev=0.6, lvl=-9)
    s.fx("fx", rev=0.5, lvl=-12)
    rise = [62, 66, 69, 74, 78, 81, 86, 90]
    for i in range(16):
        s.add("arp", e_pluck(rise[i % 8] + (0 if i < 8 else 0), 0.12, bright=2500 + 300 * i, dark=600, adec=0.2), s.at(0, i * 0.25), pan=-0.4 + 0.05 * i, gain=0.5 + 0.03 * i)
    s.add("fx", riser(4 * s.beat, 400, 10000), s.at(0))
    s.add("kick", e_kick(1.2, 0.5), s.at(1))
    s.add("fx", e_crash(2.5), s.at(1), gain=1.5)
    s.add("pad", e_pad([50, 57, 62, 66, 69, 76], 7.0, cut=3500, a=0.05, r=2.5), s.at(1))
    s.add("pad", e_bass(38, 7.0, cut=300, sub=1.0)[None, :].repeat(2, 0) * 0.5, s.at(1))
    for b, m, d in [(0, 74, 1), (1, 81, 1), (2, 86, 3)]:
        s.add("bell", fm_bell(m, d * s.beat, dec=2.0), s.at(1, b))
    return s


def west_defeat():
    s = Song("west_defeat", 70, 4, loop=False, level=-18.0, tail=5.0, room=(3.2, 0.5))
    s.fx("pad", rev=0.5, lvl=-7, width=1.3)
    s.fx("arp", delay=(0.643, 0.45, 0.4), rev=0.45, lvl=-9)
    s.fx("fx", rev=0.3, lvl=-11)
    dur = 4 * 4 * s.beat
    pad = e_pad([50, 57, 60, 65, 69], dur, cut=4000, a=0.3, r=2.0)
    t = tt(pad.shape[1])
    cut = 3000 * (220 / 3000) ** np.clip(t / dur, 0, 1)
    pad = np.stack([tv_lowpass(pad[0], cut), tv_lowpass(pad[1], cut)])
    s.add("pad", pad, 0.0)
    for i, m in enumerate([74, 72, 70, 69, 67, 65, 64, 62]):
        s.add("arp", e_pluck(m, 0.6, bright=1800 - 150 * i, dark=300, adec=0.6), s.at(0, i * 2.0), pan=0.3 if i % 2 else -0.3)
    s.add("fx", sweep_down(3.0), s.at(3, 0))
    s.add("fx", e_kick(0.5, 0.9), s.at(4, 0), gain=0.8)
    return s


# ================================================================ Rote Allianz

R_CH = {  # Tuba, Chor, Hörner
    "Cm": (36, [48, 55, 60, 63], [60, 63, 67]), "Ab": (44, [48, 56, 60, 63], [60, 63, 68]),
    "Fm": (41, [48, 53, 56, 60], [60, 65, 68]), "G": (43, [47, 50, 55, 62], [59, 62, 67]),
    "Eb": (39, [46, 51, 55, 58], [58, 63, 67]), "Bb": (46, [46, 50, 53, 58], [58, 62, 65]),
    "C": (36, [48, 55, 60, 64], [60, 64, 67]),
}
R_PROG = ["Cm", "Ab", "Fm", "G", "Cm", "Eb", "Bb", "G", "Ab", "Fm", "Cm", "G", "Cm", "Ab", "Fm", "G"]
# Marschmelodie (Trompeten), eigene Erfindung: (Schlag ab Phrasenbeginn, Ton, Dauer)
R_MEL_A = [(0, 67, 1), (1, 67, .5), (1.5, 68, .5), (2, 67, 1), (3, 63, 1), (4, 72, 2), (6, 70, 1), (7, 67, 1),
           (8, 68, 1.5), (9.5, 67, .5), (10, 65, 1), (11, 63, 1), (12, 60, 3),
           (16, 65, 1), (17, 68, 1), (18, 72, 1.5), (19.5, 70, .5), (20, 68, 2), (22, 65, 2),
           (24, 67, 1), (25, 71, 1), (26, 74, 1), (27, 77, 1), (28, 75, 1.5), (29.5, 74, .5), (30, 71, 2)]
R_MEL_A2 = [(0, 72, 1), (1, 72, .5), (1.5, 74, .5), (2, 75, 1), (3, 72, 1), (4, 67, 3),
            (8, 75, 1), (9, 74, .5), (9.5, 72, .5), (10, 70, 1), (11, 67, 1), (12, 70, 2), (14, 67, 2),
            (16, 74, 1), (17, 77, 1), (18, 74, 1), (19, 70, 1), (20, 65, 3),
            (24, 67, 1), (25, 68, .5), (25.5, 71, .5), (26, 74, 1), (27, 79, 1), (28, 77, 1), (29, 75, 1), (30, 74, 2)]
R_MEL_B = [(0, 63, 2), (2, 60, 1), (3, 56, 1), (4, 58, 2), (6, 60, 2), (8, 65, 2), (10, 68, 1), (11, 67, 1), (12, 65, 4),
           (16, 67, 1.5), (17.5, 65, .5), (18, 63, 1), (19, 62, 1), (20, 60, 4), (24, 59, 1), (25, 62, 1), (26, 65, 1), (27, 68, 1), (28, 67, 4)]
SNARE_A = [(0, 1.0, "f"), (0.75, 0.45, ""), (1, 0.7, ""), (1.5, 0.55, ""), (2, 0.9, "f"), (2.5, 0.5, ""), (2.75, 0.5, ""), (3, 0.8, ""), (3.5, 0.55, "r")]
SNARE_B = [(0, 1.0, "f"), (0.5, 0.5, ""), (1, 0.8, ""), (1.25, 0.4, ""), (1.5, 0.6, ""), (2, 0.9, ""), (2.5, 0.6, "r"), (3, 0.9, "f"), (3.5, 0.6, ""), (3.75, 0.5, "")]


def _snare_hit(s, bar, b, v, kind):
    if kind == "f":
        s.add("snare", snare_m(v * 0.5), s.at(bar, b) - 0.022, pan=0.1)
    if kind == "r":
        s.add("snare", snare_roll(0.5 * s.beat, v * 0.6, v), s.at(bar, b), pan=0.1)
    else:
        s.add("snare", snare_m(v), s.at(bar, b) + rng.normal(0, 0.003), pan=0.1)


def red_loop(mode):
    combat = mode == "combat"
    s = Song("red_" + mode, 108, 32, level=-14.0 if combat else -18.0, room=(2.6, 0.45))
    s.fx("choir", rev=0.45, lvl=(-10 if combat else -8), width=1.3)
    s.fx("horn", rev=0.35, lvl=-11)
    s.fx("trp", rev=0.3, lvl=-6)
    s.fx("bone", rev=0.3, lvl=(-7 if combat else -10))
    s.fx("tuba", rev=0.15, lvl=(-9 if combat else -11))
    s.fx("timp", rev=0.3, lvl=(-9 if combat else -11))
    s.fx("snare", rev=0.18, lvl=(-10 if combat else -17))
    s.fx("bd", rev=0.2, lvl=(-9 if combat else -14))
    s.fx("cym", rev=0.3, lvl=-15)
    for bar, ln, name in spans(R_PROG, 32):
        tuba, ch, hn = R_CH[name]
        d = ln * 4 * s.beat
        for m in ch:
            s.add("choir", choir(m, d - 0.1, "a" if combat else ("m" if bar < 16 else "o"), vel=0.75 if combat else 0.5), s.at(bar))
        s.add("timp", timpani(tuba + 12 if tuba + 12 <= 53 else tuba, 0.85 if combat else 0.45), s.at(bar))
        if not combat:
            s.add("tuba", brass(tuba, d - 0.15, vel=0.35, players=2, bright=0.6, a=0.4), s.at(bar))
            if bar >= 8:
                for m in hn:
                    s.add("horn", brass(m - 12, d - 0.2, vel=0.35, players=2, bright=0.7, a=0.5), s.at(bar), gain=0.6)
    for bar in range(32):
        tuba, ch, hn = R_CH[chord_at(R_PROG, bar)]
        end = bar % 8 == 7
        if combat:
            for b in (0, 2):
                s.add("bd", bass_drum(0.9 if b == 0 else 0.7), s.at(bar, b))
                s.add("cym", cymbal(0.35, 0.5), s.at(bar, b), pan=-0.3)
            fifth = tuba + 7 if tuba + 7 <= 50 else tuba - 5
            s.add("tuba", brass(tuba, 0.45 * s.beat, vel=0.8, players=2, bright=0.7), s.at(bar, 0))
            s.add("tuba", brass(fifth, 0.45 * s.beat, vel=0.7, players=2, bright=0.7), s.at(bar, 2))
            for b in (1, 3):
                for m in hn:
                    s.add("horn", brass(m - 12, 0.35 * s.beat, vel=0.6, players=1, bright=0.9), s.at(bar, b), pan=rng.uniform(-0.4, 0.4))
            if end:
                for b, v, k in SNARE_A[:5]:
                    _snare_hit(s, bar, b, v, k)
                s.add("snare", snare_roll(2 * s.beat, 0.3, 1.0), s.at(bar, 2), pan=0.1)
                s.add("timp", timp_roll(tuba + 12 if tuba + 12 <= 53 else tuba, 2 * s.beat, 0.3, 0.9), s.at(bar, 2))
            else:
                for b, v, k in (SNARE_A if bar % 2 == 0 else SNARE_B):
                    _snare_hit(s, bar, b, v, k)
            if bar % 8 == 0:
                s.add("cym", cymbal(2.6, 1.0), s.at(bar), pan=0.3, gain=1.6)
        else:
            if bar >= 16:
                s.add("bd", bass_drum(0.45), s.at(bar))
            if end:
                s.add("snare", snare_roll(3 * s.beat, 0.08, 0.4), s.at(bar, 1), pan=0.1)
    if combat:
        play_line(s, "trp", R_MEL_A, 0, brass, legato=0.92, vel=0.85, players=3, bright=1.2)
        play_line(s, "trp", R_MEL_A2, 8, brass, legato=0.92, vel=0.85, players=3, bright=1.2)
        play_line(s, "bone", R_MEL_B, 16, brass, legato=0.95, vel=0.8, players=3, bright=0.9)
        play_line(s, "trp", R_MEL_A, 24, brass, legato=0.92, vel=0.95, players=3, bright=1.3)
        play_line(s, "horn", R_MEL_A, 24, brass, tonic_shift=-12, legato=0.92, vel=0.8, players=2)
    else:
        play_line(s, "bone", R_MEL_B, 16, brass, legato=1.0, vel=0.4, players=2, bright=0.6, a=0.15, gain=0.7)
    return s


def red_menu():
    prog = ["Cm", "Ab", "Eb", "Bb", "Fm", "Cm", "G", "G", "Ab", "Bb", "Cm", "G"]
    s = Song("red_menu", 84, 24, level=-16.0, room=(3.0, 0.45))
    s.fx("choir", rev=0.5, lvl=-8, width=1.3)
    s.fx("horn", rev=0.4, lvl=-11)
    s.fx("trp", rev=0.4, lvl=-6)
    s.fx("tuba", rev=0.2, lvl=-11)
    s.fx("timp", rev=0.35, lvl=-10)
    s.fx("snare", rev=0.25, lvl=-15)
    s.fx("bd", rev=0.25, lvl=-12)
    s.fx("cym", rev=0.4, lvl=-14)
    for bar, ln, name in spans(prog, 24):
        tuba, ch, hn = R_CH[name]
        d = ln * 4 * s.beat
        for m in ch:
            s.add("choir", choir(m, d - 0.1, "a" if bar >= 8 else "o", vel=0.7), s.at(bar))
        s.add("tuba", brass(tuba, d - 0.2, vel=0.5, players=2, bright=0.6, a=0.25), s.at(bar))
        for m in hn:
            s.add("horn", brass(m - 12, d - 0.2, vel=0.45, players=2, bright=0.7, a=0.3), s.at(bar), gain=0.55)
        s.add("timp", timpani(tuba + 12 if tuba + 12 <= 53 else tuba, 0.75), s.at(bar))
    for bar in range(24):
        s.add("bd", bass_drum(0.55), s.at(bar))
        s.add("bd", bass_drum(0.35), s.at(bar, 2))
        if bar % 4 == 3:
            s.add("snare", snare_roll(2 * s.beat, 0.15, 0.6), s.at(bar, 2), pan=0.1)
        if bar in (8, 16):
            s.add("cym", cymbal(3.0, 0.9), s.at(bar), gain=1.5)
    play_line(s, "trp", motif(72), 0, brass, legato=0.95, vel=0.7, players=3, bright=1.0)
    play_line(s, "trp", motif(72), 8, brass, legato=0.95, vel=0.85, players=3, bright=1.15)
    play_line(s, "horn", motif(60), 8, brass, legato=0.95, vel=0.7, players=2)
    play_line(s, "trp", [(0, 75, 2), (2, 77, 1), (3, 79, 1), (4, 80, 3), (7, 79, 1), (8, 79, 4)], 16, brass, legato=0.95, vel=0.8, players=3)
    play_line(s, "trp", [(0, 75, 2), (2, 74, 2), (4, 72, 4), (8, 71, 4)], 20, brass, legato=0.95, vel=0.75, players=3)
    return s


def red_brief():
    s = Song("red_brief", 96, 16, level=-20.0, room=(3.0, 0.4))
    s.fx("choir", rev=0.45, lvl=-8, width=1.3)
    s.fx("tuba", rev=0.25, lvl=-11)
    s.fx("timp", rev=0.3, lvl=-9)
    s.fx("snare", rev=0.25, lvl=-14)
    s.fx("horn", rev=0.45, lvl=-9)
    prog = ["Cm", "Cm", "Ab", "Ab", "Fm", "Fm", "G", "G"]
    for bar, ln, name in spans(prog, 16):
        tuba, ch, hn = R_CH[name]
        d = ln * 4 * s.beat
        for m in ch[:3]:
            s.add("choir", choir(m, d - 0.2, "m", vel=0.55, a=1.0), s.at(bar))
        s.add("tuba", brass(tuba, d - 0.3, vel=0.3, players=2, bright=0.5, a=0.8), s.at(bar))
    for bar in range(16):
        s.add("timp", timpani(48, 0.6, 1.0), s.at(bar, 0))
        s.add("timp", timpani(48, 0.35, 0.8), s.at(bar, 0.6))
        if bar % 4 == 3:
            s.add("snare", snare_roll(4 * s.beat, 0.05, 0.5), s.at(bar), pan=0.1)
    play_line(s, "horn", motif(60), 8, brass, legato=0.95, vel=0.45, players=2, bright=0.8)
    return s


def red_victory():
    s = Song("red_victory", 108, 5, loop=False, level=-15.0, tail=5.0, room=(3.0, 0.5))
    s.fx("trp", rev=0.4, lvl=-6)
    s.fx("horn", rev=0.4, lvl=-9)
    s.fx("choir", rev=0.5, lvl=-9, width=1.3)
    s.fx("timp", rev=0.35, lvl=-9)
    s.fx("cym", rev=0.4, lvl=-12)
    s.fx("bd", lvl=-10)
    fan = [(0, 67, 1 / 3), (1 / 3, 67, 1 / 3), (2 / 3, 67, 1 / 3), (1, 72, 1), (2, 76, 1), (3, 79, 1), (4, 79, 1.5), (5.5, 76, 0.5), (6, 72, 0.5), (6.5, 76, 0.5), (7, 79, 1)]
    play_line(s, "trp", fan, 0, brass, legato=0.9, vel=0.95, players=3, bright=1.3)
    play_line(s, "horn", [(b, m - 12, d) for b, m, d in fan[3:]], 0, brass, legato=0.9, vel=0.8, players=2)
    for m in (72, 76, 79, 84):
        s.add("trp", brass(m, 4 * s.beat * 1.3, vel=0.95, players=2, bright=1.2), s.at(2))
    for m in (48, 52, 55, 60, 64):
        s.add("choir", choir(m, 5.0, "a", vel=0.9), s.at(2))
    s.add("timp", timp_roll(48, 4 * s.beat, 0.3, 1.0), s.at(1))
    s.add("timp", timpani(48, 1.0, 2.0), s.at(2))
    s.add("bd", bass_drum(1.0), s.at(2))
    s.add("cym", cymbal(3.5, 1.0), s.at(2), gain=1.6)
    return s


def red_defeat():
    s = Song("red_defeat", 60, 4, loop=False, level=-18.0, tail=5.0, room=(3.2, 0.4))
    s.fx("bone", rev=0.4, lvl=-7)
    s.fx("tuba", rev=0.3, lvl=-9)
    s.fx("choir", rev=0.5, lvl=-9, width=1.2)
    s.fx("timp", rev=0.35, lvl=-11)
    seq = [("Cm", 0, 2), ("Ab", 2, 2), ("Fm", 4, 2), ("G", 6, 2), ("Cm", 8, 6)]
    for name, b, d in seq:
        tuba, ch, hn = R_CH[name]
        for m in hn:
            s.add("bone", brass(m - 12, d * s.beat * 0.95, vel=0.5, players=2, bright=0.6, a=0.15), s.at(0, b))
        s.add("tuba", brass(tuba - 12 if tuba >= 40 else tuba, d * s.beat * 0.95, vel=0.5, players=2, bright=0.5), s.at(0, b))
        for m in ch[:3]:
            s.add("choir", choir(m, d * s.beat, "o", vel=0.5), s.at(0, b))
    s.add("timp", timp_roll(36 + 12, 6.0, 0.6, 0.1), s.at(0, 8))
    return s


# ================================================================ Schattenfront

S_ROOT = {"E5": 40, "F5": 41, "G5": 43, "A5": 45, "D5": 38, "C5": 48}
S_ARP = {"E5": [40, 47, 52, 55], "F5": [41, 48, 53, 57], "G5": [43, 50, 55, 59], "A5": [45, 52, 57, 60],
         "D5": [38, 45, 50, 53], "C5": [48, 55, 60, 64]}
S_PROG = ["E5", "E5", "F5", "E5", "E5", "G5", "F5", "E5", "A5", "G5", "F5", "E5", "E5", "G5", "F5", "E5"]
RIFF = ["C..P.PC..P.PC.PP", "C..P.PC..P.PP.CC"]
RIFF_END = "C...C...C.C.CCCC"
S_LEAD = [(0, 69, 2), (2, 67, 1), (3, 65, .5), (3.5, 64, .5), (4, 64, 3), (7, 62, 1),
          (8, 67, 1), (9, 69, 1), (10, 71, 1), (11, 74, 1), (12, 71, 4),
          (16, 72, 1.5), (17.5, 71, .5), (18, 69, 1), (19, 65, 1), (20, 69, 4),
          (24, 67, 1), (25, 65, 1), (26, 64, 1), (27, 62, 1), (28, 64, 4)]


def _riff_bar(s, bar, root, pat, gain=1.0):
    i = 0
    while i < 16:
        c = pat[i]
        if c == "P":
            s.add("gdist", power_chord(root, 0.2 * s.beat, mute=True, bright=0.5), s.at(bar, i * 0.25), pan=-0.5, gain=0.75 * gain)
            s.add("gdist", power_chord(root, 0.2 * s.beat, mute=True, bright=0.5), s.at(bar, i * 0.25) + 0.012, pan=0.5, gain=0.75 * gain)
        elif c == "C":
            ln = 1
            while i + ln < 16 and pat[i + ln] == ".":
                ln += 1
            d = ln * 0.25 * s.beat * 0.95
            s.add("gdist", power_chord(root, d, bright=0.75), s.at(bar, i * 0.25), pan=-0.55, gain=gain)
            s.add("gdist", power_chord(root, d, bright=0.75), s.at(bar, i * 0.25) + 0.015, pan=0.55, gain=gain)
        i += 1


def shadow_loop(mode):
    combat = mode == "combat"
    s = Song("shadow_" + mode, 96, 32, level=-14.0 if combat else -18.0, room=(2.0, 0.5))
    s.fx("gdist", drive=9.0, hp=90, lp=4800, peaks=[(1700, 0.6, 0.8), (110, 0.4, 0.6)], rev=0.12, lvl=-7)
    s.fx("gclean", drive=1.6, hp=80, lp=6000, delay=(0.469, 0.35, 0.3), rev=0.4, lvl=(-15 if combat else -8))
    s.fx("lead", drive=5.0, hp=150, lp=4000, peaks=[(1500, 0.8, 0.7)], delay=(0.469, 0.3, 0.22), rev=0.35, lvl=-7)
    s.fx("drone", rev=0.3, lvl=(-15 if combat else -11))
    s.fx("perc", rev=0.18, lvl=(-8 if combat else -10))
    s.fx("metal", rev=0.35, lvl=(-12 if combat else -16))
    s.fx("shaker", rev=0.15, lvl=(-17 if combat else -18))
    for bar, ln, name in spans(S_PROG, 32):
        s.add("drone", drone(S_ROOT[name] - 12 if S_ROOT[name] < 48 else S_ROOT[name] - 24, ln * 4 * s.beat - 0.2, cut=330, a=1.5, r=1.5), s.at(bar))
    for bar in range(32):
        name = chord_at(S_PROG, bar)
        root, arp = S_ROOT[name], S_ARP[name]
        end = bar % 8 == 7
        pat8 = [0, 1, 2, 3, 2, 1, 3, 2] if bar % 2 == 0 else [0, 2, 1, 3, 2, 3, 1, 2]
        for i in range(8):
            s.add("gclean", ks(arp[pat8[i]] + 12, 0.5 * s.beat * 1.6, bright=0.55, t60=2.2), s.at(bar, i * 0.5) + rng.normal(0, 0.004),
                  pan=-0.3 + 0.2 * (i % 4), gain=0.8 if i % 4 == 0 else 0.55)
        if combat:
            _riff_bar(s, bar, root, RIFF_END if end else RIFF[bar % 2])
            for b in (0, 1.5, 2.0, 2.75):
                s.add("perc", stomp(0.9 if b == 0 else 0.7), s.at(bar, b))
                s.add("perc", doum(0.7), s.at(bar, b) + 0.004)
            for b in (1, 3):
                s.add("metal", metal_hit(310 + 40 * (bar % 3), 0.9, 0.35), s.at(bar, b), pan=0.15)
                s.add("perc", hand_clap(0.8), s.at(bar, b), pan=-0.1)
            for i in range(8):
                if i not in (0, 4):
                    s.add("perc", tek(0.5 + 0.3 * (i % 2)), s.at(bar, i * 0.5 + 0.0), pan=0.4)
            for i in range(16):
                s.add("shaker", shaker(0.8 if i % 2 else 0.4), s.at(bar, i * 0.25), pan=-0.4)
            if bar % 8 == 0:
                s.add("perc", frame_drum(1.0), s.at(bar))
                s.add("metal", metal_hit(180, 1.0, 1.2), s.at(bar), pan=-0.3)
            if end:
                for k in range(8):
                    s.add("perc", tek(0.5 + 0.06 * k), s.at(bar, 2 + k * 0.25), pan=-0.3 + 0.08 * k)
                    s.add("perc", doum(0.4 + 0.07 * k), s.at(bar, 2 + k * 0.25))
        else:
            s.add("perc", frame_drum(0.6), s.at(bar))
            if bar >= 8:
                s.add("perc", doum(0.4), s.at(bar, 2.5))
                for i in range(8):
                    s.add("shaker", shaker(0.6 if i % 2 else 0.3), s.at(bar, i * 0.5), pan=-0.4)
            if bar >= 16:
                s.add("perc", tek(0.35), s.at(bar, 1.5), pan=0.4)
                s.add("perc", tek(0.3), s.at(bar, 3.5), pan=0.4)
            if bar % 4 == 2:
                s.add("metal", metal_hit(rng.choice([520.0, 610.0, 740.0]), 0.5, 0.9), s.at(bar, 1.5), pan=rng.uniform(-0.6, 0.6))
    if combat:
        play_line(s, "lead", S_LEAD, 16, fuzz_lead, legato=0.97)
        play_line(s, "lead", motif(76, phrygian=True), 24, fuzz_lead, legato=0.97)
        play_line(s, "lead", [(0, 79, 2), (2, 77, 1), (3, 76, 1), (4, 76, 4)], 28, fuzz_lead, legato=0.97)
    else:
        play_line(s, "gclean", [(b, m, d) for b, m, d in S_LEAD], 16, ks, legato=1.0, bright=0.75, t60=3.0, gain=0.9)
    return s


def shadow_menu():
    prog = ["E5", "E5", "G5", "F5", "E5", "E5", "D5", "F5", "A5", "G5", "F5", "E5"]
    s = Song("shadow_menu", 88, 24, level=-16.0, room=(2.4, 0.5))
    s.fx("gdist", drive=6.0, hp=90, lp=4500, peaks=[(1700, 0.5, 0.8)], rev=0.18, lvl=-8)
    s.fx("gclean", drive=1.5, hp=80, lp=6000, delay=(0.511, 0.35, 0.3), rev=0.4, lvl=-10)
    s.fx("lead", drive=4.0, hp=150, lp=3800, peaks=[(1500, 0.8, 0.7)], delay=(0.511, 0.32, 0.25), rev=0.4, lvl=-7)
    s.fx("drone", rev=0.3, lvl=-13)
    s.fx("perc", rev=0.2, lvl=-9)
    s.fx("metal", rev=0.4, lvl=-14)
    s.fx("shaker", rev=0.15, lvl=-18)
    for bar, ln, name in spans(prog, 24):
        r = S_ROOT[name]
        s.add("drone", drone(r - 12 if r < 48 else r - 24, ln * 4 * s.beat - 0.2, cut=320, a=1.2, r=1.5), s.at(bar))
    strum = "C..C..C.C..C..C."
    for bar in range(24):
        name = chord_at(prog, bar)
        root = S_ROOT[name] if S_ROOT[name] < 48 else S_ROOT[name] - 12
        if bar >= 4:
            i = 0
            while i < 16:
                if strum[i] == "C":
                    ln = 1
                    while i + ln < 16 and strum[i + ln] == ".":
                        ln += 1
                    d = ln * 0.25 * s.beat * 0.9
                    s.add("gdist", power_chord(root, d, bright=0.7), s.at(bar, i * 0.25), pan=-0.5, gain=0.9 if i == 0 else 0.7)
                    s.add("gdist", power_chord(root, d, bright=0.7), s.at(bar, i * 0.25) + 0.014, pan=0.5, gain=0.9 if i == 0 else 0.7)
                i += 1
        else:
            arp = S_ARP[name]
            for k in range(8):
                s.add("gclean", ks(arp[[0, 1, 2, 3, 2, 3, 1, 2][k]] + 12, 0.8, bright=0.6), s.at(bar, k * 0.5), pan=-0.3 + 0.15 * (k % 4))
        for b, v in ((0, 0.9), (2.5, 0.7)):
            s.add("perc", doum(v), s.at(bar, b))
        for b in (1, 1.5, 3, 3.5):
            s.add("perc", tek(0.55), s.at(bar, b), pan=0.35)
        if bar >= 4:
            s.add("metal", metal_hit(330, 0.6, 0.4), s.at(bar, 3), pan=0.1)
        for i in range(8):
            s.add("shaker", shaker(0.6 if i % 2 else 0.3), s.at(bar, i * 0.5), pan=-0.4)
        if bar % 4 == 0:
            s.add("perc", frame_drum(0.8), s.at(bar))
    play_line(s, "lead", motif(64, phrygian=True), 8, fuzz_lead, legato=0.97)
    play_line(s, "lead", motif(76, phrygian=True), 16, fuzz_lead, legato=0.97)
    play_line(s, "lead", [(0, 77, 2), (2, 76, 1), (3, 74, 1), (4, 76, 4)], 20, fuzz_lead, legato=0.97)
    return s


def shadow_brief():
    s = Song("shadow_brief", 84, 16, level=-20.0, room=(3.0, 0.5))
    s.fx("drone", rev=0.35, lvl=-9)
    s.fx("perc", rev=0.25, lvl=-10)
    s.fx("harm", delay=(0.536, 0.45, 0.4), rev=0.6, lvl=-14)
    s.fx("metal", rev=0.6, lvl=-15)
    s.fx("gclean", drive=1.4, hp=80, lp=6000, delay=(0.536, 0.35, 0.3), rev=0.45, lvl=-9)
    prog = ["E5", "E5", "F5", "E5", "E5", "E5", "D5", "E5"]
    for bar, ln, name in spans(prog, 16):
        r = S_ROOT[name]
        s.add("drone", drone(r - 12 if r < 48 else r - 24, ln * 4 * s.beat - 0.3, cut=300, a=2.0, r=2.0), s.at(bar))
    for bar in range(16):
        s.add("perc", frame_drum(0.7), s.at(bar, 0))
        s.add("perc", frame_drum(0.45), s.at(bar, 0.6))
        if bar % 2 == 1:
            m = [88, 83, 95, 88][bar // 2 % 4]
            s.add("harm", ks(m, 0.6, bright=0.95, t60=1.4), s.at(bar, 2.0), pan=0.5)
        if bar % 4 == 2:
            s.add("metal", metal_hit(rng.choice([260.0, 390.0]), 0.6, 2.0), s.at(bar, 1.0), pan=-0.5)
    play_line(s, "gclean", motif(64, phrygian=True), 8, ks, legato=1.0, bright=0.7, t60=3.0)
    return s


def shadow_victory():
    s = Song("shadow_victory", 96, 5, loop=False, level=-15.0, tail=5.0, room=(2.8, 0.55))
    s.fx("gdist", drive=8.0, hp=90, lp=4800, peaks=[(1700, 0.6, 0.8)], rev=0.25, lvl=-7)
    s.fx("lead", drive=5.0, hp=150, lp=4000, peaks=[(1500, 0.8, 0.7)], delay=(0.469, 0.3, 0.25), rev=0.45, lvl=-7)
    s.fx("perc", rev=0.25, lvl=-8)
    s.fx("metal", rev=0.4, lvl=-11)
    for k in range(16):
        v = 0.3 + 0.045 * k
        s.add("perc", doum(v) if k % 2 == 0 else tek(v), s.at(0, k * 0.25), pan=-0.3 + 0.04 * k)
    _riff_bar(s, 0, 40, "P.P.P.P.PPPPPPPP", gain=0.8)
    s.add("gdist", power_chord(40, 6.0, bright=0.85), s.at(1), pan=-0.5)
    s.add("gdist", power_chord(40, 6.0, bright=0.85), s.at(1) + 0.015, pan=0.5)
    s.add("lead", fuzz_lead(76, 5.0, glide_from=74), s.at(1, 0.5))
    s.add("perc", stomp(1.0), s.at(1))
    s.add("perc", frame_drum(1.0), s.at(1))
    s.add("metal", metal_hit(160, 1.0, 2.5), s.at(1), pan=0.3)
    s.add("metal", metal_hit(240, 0.8, 2.0), s.at(1) + 0.01, pan=-0.3)
    return s


def shadow_defeat():
    s = Song("shadow_defeat", 60, 4, loop=False, level=-18.0, tail=5.0, room=(3.2, 0.45))
    s.fx("gclean", drive=1.5, hp=80, lp=5000, delay=(0.75, 0.4, 0.35), rev=0.55, lvl=-8)
    s.fx("drone", rev=0.35, lvl=-10)
    s.fx("perc", rev=0.3, lvl=-12)
    s.fx("gdist", drive=6.0, hp=90, lp=3500, rev=0.3, lvl=-12)
    dr = drone(28, 12.0, cut=400, a=0.5, r=3.0)
    t = tt(len(dr))
    s.add("drone", tv_lowpass(dr, 400 * (90 / 400) ** np.clip(t / 12.0, 0, 1)), 0.0)
    for i, m in enumerate([64, 62, 60, 59, 57, 53, 52]):
        s.add("gclean", ks(m, 2.0 * s.beat, bright=0.6, t60=3.0), s.at(0, i * 2.0) + rng.normal(0, 0.01), pan=0.25 if i % 2 else -0.25)
    for b in (0, 4, 8):
        s.add("perc", frame_drum(0.6 - 0.15 * b / 4), s.at(0, b))
    s.add("gdist", power_chord(40, 4.0, bright=0.5), s.at(3, 2))
    return s


# ================================================================ Kampagne (fraktionslos)

C_CH = {"Am": (45, [57, 60, 64], [69, 72, 76]), "F": (41, [57, 60, 65], [65, 69, 72]), "C": (36, [55, 60, 64], [67, 72, 76]),
        "G": (43, [55, 59, 62], [67, 71, 74]), "Dm": (38, [57, 62, 65], [65, 69, 74]), "E": (40, [56, 59, 64], [68, 71, 76])}


def campaign():
    prog = ["Am", "F", "C", "G", "Am", "F", "Dm", "E", "F", "G", "C", "E"]
    s = Song("campaign", 72, 24, level=-18.0, room=(3.2, 0.55))
    s.fx("piano", rev=0.4, lvl=-7)
    s.fx("strings", rev=0.5, lvl=-9, width=1.3)
    s.fx("choir", rev=0.55, lvl=-11, width=1.3)
    s.fx("horn", rev=0.45, lvl=-10)
    s.fx("gclean", drive=1.4, hp=80, lp=6000, delay=(0.625, 0.3, 0.25), rev=0.45, lvl=-10)
    s.fx("bell", delay=(0.833, 0.3, 0.25), rev=0.55, lvl=-12)
    s.fx("timp", rev=0.4, lvl=-13)
    for bar, ln, name in spans(prog, 24):
        bass, mid, high = C_CH[name]
        d = ln * 4 * s.beat
        s.add("strings", strings([bass] + mid, d, cut=1300 if bar < 8 else 1900, a=1.4), s.at(bar))
        if bar >= 8:
            for m in mid:
                s.add("choir", choir(m - 12 if m > 60 else m, d - 0.2, "u", vel=0.45, a=1.0), s.at(bar))
        if bar % 8 == 0:
            s.add("timp", timpani(bass + 12 if bass + 12 <= 53 else bass, 0.5, 2.0), s.at(bar))
    for bar in range(24):
        bass, mid, high = C_CH[chord_at(prog, bar)]
        lh = [bass, bass + 7, bass + 12, mid[1] - 12 + 12, bass + 12, bass + 7, bass + 12, mid[2]]
        for i, m in enumerate(lh):
            s.add("piano", piano(m, 0.9, 0.42 + (0.12 if i == 0 else 0)), s.at(bar, i * 0.5), pan=-0.15)
    play_line(s, "piano", motif(69), 0, piano, legato=1.0, vel=0.65)
    play_line(s, "bell", motif(81), 4, fm_bell, legato=0.8, dec=2.0)
    play_line(s, "horn", motif(57), 8, brass, legato=0.95, vel=0.5, players=2, bright=0.8, a=0.12)
    play_line(s, "gclean", motif(69), 16, ks, legato=1.0, bright=0.7, t60=3.0)
    play_line(s, "piano", motif(81), 16, piano, legato=1.0, vel=0.55)
    return s


# ================================================================ Ablauf

TRACKS = {
    "west_menu": west_menu, "west_build": lambda: west_loop("build"), "west_combat": lambda: west_loop("combat"),
    "west_brief": west_brief, "west_victory": west_victory, "west_defeat": west_defeat,
    "red_menu": red_menu, "red_build": lambda: red_loop("build"), "red_combat": lambda: red_loop("combat"),
    "red_brief": red_brief, "red_victory": red_victory, "red_defeat": red_defeat,
    "shadow_menu": shadow_menu, "shadow_build": lambda: shadow_loop("build"), "shadow_combat": lambda: shadow_loop("combat"),
    "shadow_brief": shadow_brief, "shadow_victory": shadow_victory, "shadow_defeat": shadow_defeat,
    "campaign": campaign,
}


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    names = [a for a in args if a in TRACKS] or list(TRACKS)
    for nm in names:
        t0 = time.time()
        print("Musik %s ..." % nm)
        song = TRACKS[nm]()
        data = song.render()
        path = write(nm, data)
        peak = 20 * np.log10(np.max(np.abs(data)) + 1e-9)
        rms = 20 * np.log10(np.sqrt(np.mean(data ** 2)) + 1e-9)
        print("  -> %s  %.1f s  Spitze %.1f dB  RMS %.1f dB  (%.0f s Rechenzeit)" % (os.path.relpath(path, ROOT), data.shape[1] / SR, peak, rms, time.time() - t0))


main()
