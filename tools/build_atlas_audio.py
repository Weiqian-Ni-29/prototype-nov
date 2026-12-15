"""Synthesize the chapter soundscape as 22 kHz mono PCM from oscillators and filtered noise."""
from pathlib import Path
import wave

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parents[1] / "game" / "assets" / "audio"
RNG = np.random.default_rng(2712)
TAU = 2 * np.pi


def timebase(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def noise(t, center, bandwidth):
    # Periodic band-limited noise. Smooth, seamless edges on the ambient loops.
    freq = np.fft.rfftfreq(len(t), 1 / RATE)
    spectrum = np.exp(-0.5 * ((freq - center) / bandwidth) ** 2)
    signal = np.fft.irfft(spectrum * np.exp(1j * RNG.uniform(0, TAU, len(freq))), n=len(t))
    return signal / signal.std()


def save(name, samples, loop=False):
    samples -= samples.mean()
    if not loop:
        samples[:44] *= np.linspace(0, 1, 44)
        samples[-200:] *= np.linspace(1, 0, 200)
    with wave.open(str(OUT / f"atlas_{name}.wav"), "wb") as f:
        f.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        f.writeframes((samples * (27300 / np.abs(samples).max())).astype("<i2").tobytes())


def tone(t, hz, decay):
    return np.sin(TAU * t * hz) * np.exp(-decay * t)


def transitions():
    """Short cues with their own seed, so updating them never changes ambience."""
    global RNG
    RNG = np.random.default_rng(4621)
    t = timebase(1.13)
    # A falling pitched thump and a pair of dissimilar iron panels. The tail
    # is already quiet when the doors clear the edges of the viewport.
    hit = np.sin(TAU * (48*t + 1.67*(1 - np.exp(-48*t)))) * np.exp(-5.8*t)
    hit += .42 * noise(t, 114, 25) * np.exp(-9*t)
    hit += .34 * noise(t, 1800, 1220) * np.exp(-64*t)
    for offset, root in [(0, 138), (.021, 155)]:
        s = np.maximum(0, t-offset)
        for harmonic, amp in [(1, .51), (2.6, .27), (5.15, .22), (9.3, .08)]:
            hit += amp * tone(s, root*harmonic, 7+harmonic*1.6)
    for echo in [.057, .111, .172]:
        lag = int(RATE * echo)
        hit[lag:] += (.21-echo*.67)*hit[:-lag].copy()
    save("iron", np.tanh(hit*1.16))
    t = timebase(.82)
    draft = noise(t, 166, 90) + noise(t, 690, 355)*.38
    crackle = noise(t, 3470, 1900) * (.37+.29*np.sin(TAU*(37*t+4*np.sin(13*t))))
    save("embers", (draft + crackle) * (1-np.exp(-39*t)) * np.exp(-3.7*t))
    t = timebase(1.83)
    sweep = np.sin(np.pi*t/1.83)**.85
    ship = sum(tone(t, freq, 1.8)*amp for freq,amp in [(109,1), (110.3,.55), (218,.5), (336,.19)])
    save("ferry", (ship * 2.2 + noise(t, 770, 460)*.22 + noise(t, 185, 92)*.26) * sweep)
    rollers = np.sin(TAU*(4*t+1.22*t*t))**16
    save("cable", sweep * (noise(t, 156, 37)*.4 + tone(t, 318+11*t,.75)
         + (noise(t, 1280, 380)*.33 + np.sin(TAU*140*t))*rollers))
    save("glider", sweep * (noise(t, 170, 92)*.64 + noise(t, 940, 279)*.24
         + .26*np.sin(TAU*(247*t-43*t*t)) + .27*np.sin(TAU*(67*t+12*t*t))))


def build():
    t = timebase(8)
    gust = np.sin(TAU * t / 8)
    save("wind", (noise(t, 135, 65) + 0.35 * noise(t, 410, 170)) * (0.8 + 0.25 * gust)
         + 0.14 * noise(t, 760, 28) * (1 - gust), True)
    rain = noise(t, 3200, 1950) * 0.22 + noise(t, 780, 300) * 0.23
    water = (0.65 * noise(t, 390, 240) + 0.27 * noise(t, 1850, 1100)) * (0.72 + 0.24 * np.sin(TAU * t / 4))
    for bed, count in [(rain, 810), (water, 270)]:
        for _ in range(count):
            drop = timebase(0.085)
            start = RNG.integers(0, len(t))
            hz = RNG.uniform(520, 1800) if bed is water else RNG.uniform(2000, 6100)
            splash = tone(drop, hz * (0.88 + 2.4 * drop), RNG.uniform(42, 165))
            bed[(start + np.arange(len(drop))) % len(t)] += RNG.uniform(0.14, 1.1) * splash
    save("rain", rain, True)
    save("water", water, True)
    save("forge", noise(t, 94, 42) + noise(t, 750, 540) * (0.26 + 0.18 * np.cos(TAU * t))
         + 0.24 * np.sin(TAU * t * 106) * (0.7 + 0.3 * gust), True)
    t = timebase(4.8)
    bell = sum(amp * (tone(t, hz, decay) + 0.45 * tone(t, hz + 1.31, decay)) for hz, amp, decay in
               [(146, .45, .78), (293, .8, .86), (348, .32, .9), (436, .3, 1.1),
                (612, .69, 1.52), (799, .38, 2.8), (1049, .23, 3.1), (1552, .32, 4.3)])
    save("bell", bell + 0.26 * noise(t, 1300, 630) * np.exp(-90 * t))
    t = timebase(1.65)
    hiss = noise(t, 3950, 2150) + noise(t, 840, 270) * .57
    save("steam", hiss * (1 - np.exp(-54*t)) * np.exp(-2.35*t) + tone(t, 487, 4) + .6 * tone(t, 302 + t*55, 3))
    t = timebase(.46)
    save("latch", noise(t, 785, 381) * (0.22 + 0.12*np.cos(TAU * t * 27)) + .51 * tone(t, 156-120*t, 3)
         + 1.7 * tone(np.maximum(t-.35, 0), 94, 25) + .41 * tone(np.maximum(t-.35, 0), 685, 40))
    t = timebase(.19)
    save("step", (noise(t, 380, 205) * .6 + noise(t, 2600, 1340) * .25) * np.exp(-31*t)
         + tone(t, 144 - t*230, 25) + .49 * tone(t, 263, 31))
    save("tick", tone(t, 946, 70) + tone(t, 1305, 81) + noise(t, 3400, 800) * np.exp(-95*t))
    transitions()


if __name__ == "__main__":
    build()
