#!/usr/bin/env python3
"""mksnd.py OUT: the sounds, from noise and sines (nothing recorded). uwf_under is a loop for StartAudioStream, which takes MP3 only (ffmpeg makes it)."""
import os, subprocess, sys, tempfile, wave
import numpy as np
OUT = sys.argv[1] + '/'; TMP = tempfile.mkdtemp(); R = 44100
rng = np.random.default_rng(3)
def band(x, lo, hi, loop=False):
    """A soft band-pass; on a whole loop it stays seamless."""
    F = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / R)
    return np.fft.irfft(F * (1 / (1 + (f / hi) ** 4)) * (f / (f + lo + 1e-9)) ** 2, len(x))
def blip(f0, f1, d, a=1.0):
    """One bubble: a sine that climbs and dies."""
    t = np.arange(int(d * R)) / R; f = f0 + (f1 - f0) * (t / d) ** 1.5
    return a * np.sin(2 * np.pi * np.cumsum(f) / R) * np.exp(-t * 5.5 / d) * np.minimum(1, t / .003)
def put(x, at, s, wrap=False):
    i = int(at * R)
    if wrap: x[(i + np.arange(len(s))) % len(x)] += s
    else: s = s[:max(0, len(x) - i)]; x[i:i + len(s)] += s
def norm(x, p): return x / np.abs(x).max() * p
def wav(name, x):
    with wave.open(name, 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())
def bubbles(x, n, t0, t1, lo, hi, a, wrap=False):
    for _ in range(n):
        f = np.exp(rng.uniform(np.log(lo), np.log(hi))); put(x, rng.uniform(t0, t1), blip(f, f * rng.uniform(1.25, 1.9), rng.uniform(.04, .12) * (500 / f) ** .3, a * rng.uniform(.3, 1)), wrap)

# Under water: a deep moving hush, a slow surge, far bubbles. 24 s, seamless.
n = 24 * R; t = np.arange(n) / R; w = 2 * np.pi / 24
x = norm(band(rng.standard_normal(n), 40, 170), 1) * (.75 + .25 * np.sin(3 * w * t)) + .30 * norm(band(rng.standard_normal(n), 150, 520), 1) * (.55 + .45 * np.sin(5 * w * t + 1.1)) * (.7 + .3 * np.sin(11 * w * t))
b = np.zeros(n)
for c in (2.0, 7.4, 11.8, 17.1, 21.0): bubbles(b, 5, c, c + .8, 260, 620, .10, True)
wav(TMP + '/under.wav', norm(x + band(b, 100, 700) * 1.0, .55))
subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', TMP + '/under.wav', '-ac', '2', '-c:a', 'libmp3lame', '-b:a', '128k', '-write_xing', '0', '-id3v2_version', '0', '-map_metadata', '-1', '-f', 'mp3', TMP + '/under.mp3'], check=True)
open(OUT + 'uwf_under.bmu', 'wb').write(b'BMU V1.0' + open(TMP + '/under.mp3', 'rb').read())

def splash(d, big):
    n = int(d * R); t = np.arange(n) / R
    slap = band(rng.standard_normal(n), 90, 900 if big else 1400) * np.exp(-t * (9 if big else 14)) * np.minimum(1, t / .004)
    wash = band(rng.standard_normal(n), 500, 3800) * np.minimum(1, t / .05) * np.exp(-t * (3.2 if big else 5))
    x = norm(slap, .9 if big else .5) + norm(wash, .42)
    bubbles(x, 34 if big else 16, .08, d * .6, 350, 1500, .22)
    return norm(x * np.minimum(1, (d - t) / .15), .8 if big else .5)
wav(OUT + 'uwf_splash_l.wav', splash(1.7, True)); wav(OUT + 'uwf_splash_s.wav', splash(1.0, False))
# Coming up: water pouring off, no slap.
n = int(1.6 * R); t = np.arange(n) / R; x = norm(band(rng.standard_normal(n), 600, 4200) * np.minimum(1, t / .07) * np.exp(-t * 3), .6)
bubbles(x, 40, .15, 1.2, 700, 2600, .16); wav(OUT + 'uwf_rise.wav', norm(x * np.minimum(1, (1.6 - t) / .2), .55))
for k in (1, 2, 3):
    n = int(1.3 * R); x = np.zeros(n); bubbles(x, 9 + 3 * k, 0, .9, 280, 900, .7); wav(OUT + f'uwf_bub{k}.wav', norm(band(x, 80, 1500), .42))
n = int(1.5 * R); t = np.arange(n) / R; x = norm(band(rng.standard_normal(n), 60, 420) * np.minimum(1, t / .02) * np.exp(-t * 5), .55); bubbles(x, 45, 0, 1.0, 240, 1100, .35); wav(OUT + 'uwf_plunge.wav', norm(band(x, 50, 1400), .6))
