"""Crea resources/nebula.png: el mapa de gas del fondo. Todo sale de ruido propio; no usa red ni créditos.
Rojo: gas ancho. Verde: filamentos. Azul: polvo oscuro. Se repite sin costuras.
Uso: python scripts/make_nebula.py   (pide numpy y Pillow)"""
from pathlib import Path

import numpy as np
from PIL import Image

SIDE = 1024
rng = np.random.default_rng(1994)
freq = np.hypot(*np.meshgrid(np.fft.fftfreq(SIDE) * SIDE, np.fft.fftfreq(SIDE) * SIDE))


def noise(slope: float, low: float = 1.0) -> np.ndarray:
    """Ruido fractal que se repite; `slope` alto = más suave, `low` quita las manchas más grandes."""
    spectrum = np.fft.fft2(rng.standard_normal((SIDE, SIDE)))
    out = np.fft.ifft2(spectrum * np.where(freq < low, 0.0, np.maximum(freq, 1.0) ** -slope)).real
    return out / out.std()


def bend(image: np.ndarray, x: np.ndarray, y: np.ndarray, reach: float) -> np.ndarray:
    """Arrastra la imagen por un campo: da remolinos en vez de manchas redondas."""
    row, col = np.mgrid[0:SIDE, 0:SIDE].astype(float)
    row, col = row + y * reach, col + x * reach
    r0, c0 = np.floor(row).astype(int), np.floor(col).astype(int)
    fr, fc = row - r0, col - c0
    at = lambda r, c: image[r % SIDE, c % SIDE]
    return (at(r0, c0) * (1 - fr) + at(r0 + 1, c0) * fr) * (1 - fc) + (at(r0, c0 + 1) * (1 - fr) + at(r0 + 1, c0 + 1) * fr) * fc


def step(low: float, high: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


wx, wy = noise(2.3), noise(2.3)
gas = bend(noise(1.62), wx, wy, 26.0)
# Relieve: la luz viene de arriba a la izquierda y las nubes se hacen sombra.
relief = (np.roll(gas, (5, 5), (0, 1)) - np.roll(gas, (-5, -5), (0, 1)))
gas = step(-0.7, 2.3, gas) * np.clip(1.0 - relief * 0.8, 0.3, 1.8)
ridges = bend(1.0 - np.abs(noise(1.95, 2.0)) * 0.8, wy, wx, 40.0)
fine = bend(1.0 - np.abs(noise(1.6, 5.0)), wx, wy, 30.0)
threads = np.clip(ridges, 0, 1) ** 2.6 * (0.4 + 0.6 * np.clip(fine, 0, 1)) * step(-0.8, 1.4, bend(noise(2.2), wy, wx, 20.0))
lanes = step(0.2, 2.2, bend(noise(1.6, 2.0), wx, wy, 32.0))

out = np.stack([np.clip(layer / np.percentile(layer, 99.8), 0.0, 1.0) for layer in (gas, threads, lanes)], axis=-1)
Image.fromarray((out * 255.0 + rng.random(out.shape)).clip(0, 255).astype(np.uint8)).save(Path(__file__).parent.parent / "resources" / "nebula.png", optimize=True)
