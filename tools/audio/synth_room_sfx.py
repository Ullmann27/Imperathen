#!/usr/bin/env python3
"""Room sound of the I-01 family house morning, procedurally synthesized.

Same physical models and helpers as synth_sfx.py (modal resonators driven by
contact pulses, filtered noise), own work with fixed seeds, no recordings.
Writes only the "room" event set to <out>/room/ and merges those entries into
<out>/sfx_manifest.json. The 130 existing combat and footstep files are not
regenerated, so their bytes and checksums stay exactly as they are.

Sounds (Regieentscheidung I-01, docs/16_opening/I01_BECHER_EINSTIEG_REGIE_20261210.md):
  coin_cup      one silver coin alone in a clay cup, jolted by a hammer blow:
                one bright clink, two or three short rattles, then nothing
  drip_loop     water dripping from the eaves onto wet stone after the rain
  fire_loop     small hearth fire: soft roar and sparse crackles
  knife_crust   a knife cutting through bread crust (one stroke)
  cart_far      a distant ox cart on the road, low and muffled
  march_far     a column marching away in the distance (the prologue's legion)
  limp          heavy uneven double steps on straw (a lame ox in a stall)
  rain_loop     steady rain on roofs and mud, the prologue's rain into the house
  splash        a full bucket slapping into the well water / spilling on stone
  leak_loop     a thin jet from the leaking bucket onto wet stone

Usage: python -I tools/audio/synth_room_sfx.py --out prototype/assets/audio/sfx
"""
import argparse, hashlib, json, sys
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).resolve().parent))
from synth_sfx import SR, bp, hp, lp, env_exp, pulse, modal, finish  # noqa: E402

VERSION = 1
EVENT = "room"
# Fired earthenware cup: few, strongly damped wall modes.
CLAY = [(1130, 0.030, 1.0), (2480, 0.020, 0.55), (3920, 0.012, 0.35), (640, 0.040, 0.3)]
# Small silver disc (denarius, about 18 mm, 3.9 g): high, short free-plate modes.
COIN = [(5230, 0.090, 1.0), (8940, 0.060, 0.55), (12700, 0.035, 0.3), (6810, 0.070, 0.4)]


def _place(out, sound, at):
    k = int(at * SR)
    if k >= len(out):
        return
    end = min(len(out), k + len(sound))
    out[k:end] += sound[:end - k]


def _norm(x):
    return x / (np.max(np.abs(x)) + 1e-9)


def _ring(excitation, modes, rng, length, tau_scale=1.0):
    """modal() with a 15 ms raised-cosine tail, so a resonance that is still
    sounding at the buffer end decays instead of clicking off."""
    x = modal(excitation, modes, rng, length=length, tau_scale=tau_scale)
    f = min(int(0.015 * SR), len(x) // 3)
    x[-f:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(f) / f)
    return x


def coin_cup(rng):
    """A single coin, lifted by the blow and falling back: clink, rattles."""
    out = np.zeros(int(0.9 * SR))
    t = 0.01
    energy = 1.0
    for bounce in range(int(rng.integers(3, 5))):
        coin = _ring(pulse(0.08), COIN, rng, 0.35, tau_scale=0.55 + 0.45 * energy)
        cup = _ring(pulse(0.25), CLAY, rng, 0.16)
        _place(out, _norm(coin) * 0.9 * energy, t)
        _place(out, _norm(cup) * 0.35 * energy, t)
        # Each bounce is lower and quicker (coefficient of restitution ~0.45).
        t += rng.uniform(0.055, 0.085) * (0.62 ** bounce) + 0.012
        energy *= rng.uniform(0.38, 0.5)
    # The coin settles with a short slide on the glazed bottom.
    n = int(0.07 * SR)
    slide = bp(rng.standard_normal(n), 3500, 9000) * np.linspace(1, 0, n) ** 2 * 0.05
    _place(out, slide, t)
    return out


def _drop(rng):
    """One drop into a thin film of water on stone: Minnaert bubble plink."""
    n = int(0.06 * SR)
    t = np.arange(n) / SR
    f0 = rng.uniform(900, 1800)
    # The bubble's pitch rises as it shrinks and surfaces.
    freq = f0 * (1 + rng.uniform(0.6, 1.4) * t / 0.06)
    phase = 2 * np.pi * np.cumsum(freq) / SR
    plink = np.sin(phase) * np.exp(-t / rng.uniform(0.010, 0.022))
    tap = bp(rng.standard_normal(n), 1500, 7000) * env_exp(n, 0.0015) * 0.5
    return plink * rng.uniform(0.4, 1.0) + tap


def _loop(x, fade=0.35):
    """Seamless loop: crossfade the tail into the head, keep the length."""
    f = int(fade * SR)
    head = x[:f].copy()
    tail = x[-f:]
    ramp = np.sin(0.5 * np.pi * np.linspace(0, 1, f)) ** 2
    x[:f] = head * ramp + tail * (1 - ramp)
    return x[:-f]


def drip_loop(rng):
    out = np.zeros(int(9.35 * SR))
    t = rng.uniform(0.05, 0.3)
    while t < 9.2:
        _place(out, _drop(rng), t)
        # Two eave spots: a steady one and an irregular one.
        t += rng.choice([rng.uniform(0.55, 0.8), rng.uniform(0.9, 1.7)])
    wet = lp(rng.standard_normal(len(out)), 600) * 0.004
    return _loop(out + wet)


def fire_loop(rng):
    n = int(10.35 * SR)
    roar = lp(np.cumsum(rng.standard_normal(n)) * 0.002, 280)
    roar = hp(roar, 40) * (0.8 + 0.2 * np.sin(2 * np.pi * 0.23 * np.arange(n) / SR))
    roar = _norm(roar) * 0.35
    crackle = np.zeros(n)
    t = 0.0
    while t < 10.2:
        t += rng.exponential(0.22)
        d = int(rng.uniform(0.0006, 0.003) * SR)
        c = bp(rng.standard_normal(d), 1200, 7000) * np.hanning(d)
        _place(crackle, _norm(c) * rng.uniform(0.15, 1.0) ** 2, t)
    return _loop(roar + crackle * 0.6)


def knife_crust(rng):
    """One stroke: crust breaking in grains, then the soft crumb."""
    n = int(0.75 * SR)
    out = np.zeros(n)
    for _ in range(int(rng.integers(40, 60))):
        k = rng.uniform(0.0, 0.42)
        d = int(rng.uniform(0.001, 0.004) * SR)
        g = bp(rng.standard_normal(d), 1500, 6000) * np.hanning(d)
        _place(out, _norm(g) * rng.uniform(0.2, 1.0) * (1 - k / 0.5), k)
    crumb = lp(rng.standard_normal(n), 900) * env_exp(n, 0.25) * 0.08
    return out + crumb


def cart_far(rng):
    n = int(6.0 * SR)
    t = np.arange(n) / SR
    rumble = lp(rng.standard_normal(n), 160) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.9 * t))
    creaks = np.zeros(n)
    k = 0.3
    while k < 5.6:
        d = int(rng.uniform(0.12, 0.3) * SR)
        f = rng.uniform(350, 650)
        tt = np.arange(d) / SR
        creak = np.sin(2 * np.pi * f * tt * (1 + 0.08 * tt)) * np.hanning(d) * (1 + 0.3 * rng.standard_normal(d) * 0.1)
        _place(creaks, creak * rng.uniform(0.2, 0.5), k)
        k += rng.uniform(0.7, 1.4)
    # Distance: little high end left, slow swell in and out.
    swell = np.sin(np.pi * t / 6.0) ** 1.5
    return lp(_norm(rumble) * 0.8 + creaks * 0.35, 1100) * swell


def march_far(rng):
    """Many feet in step, dying away: the prologue column leaves."""
    n = int(6.0 * SR)
    out = np.zeros(n)
    t = 0.05
    while t < 5.8:
        step = np.zeros(int(0.25 * SR))
        for _ in range(int(rng.integers(6, 10))):
            d = int(0.25 * SR)
            body = lp(rng.standard_normal(d), 220) * env_exp(d, 0.03)
            _place(step, body * rng.uniform(0.5, 1.0), rng.uniform(0.0, 0.05))
        _place(out, step, t)
        t += 0.55 + rng.uniform(-0.02, 0.02)
    fade = np.linspace(1, 0.05, n) ** 1.6
    return lp(out, 500) * fade


def limp(rng):
    """Heavy hoof, light hoof, pause: an ox shifting off a sore leg on straw."""
    n = int(4.0 * SR)
    out = np.zeros(n)
    t = 0.1
    while t < 3.6:
        for weight, offset in ((1.0, 0.0), (0.45, rng.uniform(0.16, 0.24))):
            d = int(0.3 * SR)
            thud = _ring(pulse(4.0), [(rng.uniform(55, 75), 0.06, 1.0), (rng.uniform(120, 150), 0.04, 0.5)], rng, 0.3)
            straw = bp(rng.standard_normal(d), 1500, 5000) * env_exp(d, 0.03) * 0.25
            _place(out, (_norm(thud) + straw) * weight, t + offset)
        t += rng.uniform(0.95, 1.35)
    return out


def rain_loop(rng):
    """Steady rain: a dense bed of tiny impacts, some on wet thatch, some on
    puddles (pitched plinks), with the low hiss of the whole yard."""
    n = int(12.35 * SR)
    bed = bp(rng.standard_normal(n), 400, 7000) * 0.05
    bed *= 1 + 0.15 * np.sin(2 * np.pi * 0.11 * np.arange(n) / SR)
    out = bed.copy()
    t = 0.0
    while t < 12.2:
        t += rng.exponential(0.012)
        d = int(rng.uniform(0.0004, 0.002) * SR)
        g = hp(rng.standard_normal(d), 1500) * np.hanning(d)
        _place(out, _norm(g) * rng.uniform(0.02, 0.18) ** 1.5, t)
    t = 0.0
    while t < 12.0:
        t += rng.exponential(0.09)
        _place(out, _drop(rng) * rng.uniform(0.05, 0.25), t)
    return _loop(lp(out, 9000))


def splash(rng):
    """A water mass hitting water: slap, body, falling droplets."""
    n = int(1.2 * SR)
    t = np.arange(n) / SR
    slap = bp(rng.standard_normal(n), 250, 4000) * np.exp(-t / 0.05)
    body = lp(rng.standard_normal(n), 900) * np.exp(-t / 0.18) * 0.6
    out = _norm(slap) + _norm(body) * 0.5
    k = 0.03
    while k < 0.9:
        _place(out, _drop(rng) * rng.uniform(0.1, 0.45) * (1 - k / 1.0), k)
        k += rng.exponential(0.035)
    return out


def leak_loop(rng):
    """A pencil-thin jet onto wet stone: continuous bright flutter."""
    n = int(6.35 * SR)
    jet = bp(rng.standard_normal(n), 1200, 6500)
    flutter = 1 + 0.35 * lp(rng.standard_normal(n), 14) / 0.02
    out = _norm(jet * np.clip(flutter, 0.3, 1.8)) * 0.5
    t = 0.0
    while t < 6.2:
        t += rng.exponential(0.05)
        _place(out, _drop(rng) * rng.uniform(0.1, 0.4), t)
    return _loop(out)


SOUNDS = [
    ("coin_cup", coin_cup, 3, -6.0, False),
    ("drip_loop", drip_loop, 1, -16.0, True),
    ("fire_loop", fire_loop, 1, -18.0, True),
    ("knife_crust", knife_crust, 3, -14.0, False),
    ("cart_far", cart_far, 1, -22.0, False),
    ("march_far", march_far, 1, -22.0, False),
    ("limp", limp, 2, -16.0, False),
    ("rain_loop", rain_loop, 1, -14.0, True),
    ("splash", splash, 3, -8.0, False),
    ("leak_loop", leak_loop, 1, -18.0, True),
]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    out = Path(a.out)
    manifest_path = out / "sfx_manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    kept = [entry for entry in manifest["sounds"] if entry.get("event") != EVENT]
    entries = []
    seed = 7000
    for name, make, variants, peak_db, loop in SOUNDS:
        for i in range(variants):
            seed += 1
            data = make(np.random.default_rng(seed))
            if loop:
                data = (data / (np.max(np.abs(data)) + 1e-12) * 10 ** (peak_db / 20)).astype(np.float32)
            else:
                data = finish(data, peak_db)
            path = out / EVENT / f"{name}_{i:02d}.wav"
            path.parent.mkdir(parents=True, exist_ok=True)
            sf.write(path, data, SR, subtype="PCM_16")
            entries.append({"event": EVENT, "name": name, "variant": i, "file": str(path.relative_to(out)), "seed": seed,
                            "params": {"generator": "tools/audio/synth_room_sfx.py", "version": VERSION, "loop": loop},
                            "duration_s": round(sf.info(path).duration, 3),
                            "sha256": hashlib.sha256(path.read_bytes()).hexdigest()})
    manifest["sounds"] = kept + entries
    manifest_path.write_text(json.dumps(manifest, indent=1, ensure_ascii=False), encoding="utf-8")
    print("SYNTH_ROOM_SFX_DONE", len(entries))


if __name__ == "__main__":
    main()
