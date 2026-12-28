"""Quema la lámina de la portada: `planeta_roto_vivo.webp` -> `resources/menu/planeta_roto.webp`. Uso: python quemar.py (pide numpy y Pillow)."""
import os
import numpy as np
from PIL import Image, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__))
src = Image.open(f'{HERE}/planeta_roto_vivo.webp').convert('RGB')
c = np.asarray(src, np.float32) / 255; h, w = c.shape[:2]
CX, CY, R = 1295.85, 910.86, 932.0          # disco del planeta, en píxeles; el mismo de `escena.py`
yy, xx = np.mgrid[:h, :w].astype(np.float32); far = np.hypot(xx - CX, yy - CY)
def step(a, b, x): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
def blur(a, r): return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), np.float32) / 255
rng = np.random.default_rng(5)
def noise(n):
    """Ruido suave de varias escalas, de 0 a 1."""
    out = 0
    for k, a in ((n, .5), (n * 2, .27), (n * 4, .15), (n * 8, .08)):
        g = Image.fromarray((rng.random((k * h // w + 1, k)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC); out = out + a * np.asarray(g, np.float32) / 255
    return out
r_, g_, b_ = c[..., 0], c[..., 1], c[..., 2]; lum = c @ np.float32([.3, .5, .2])
hot = np.maximum(step(.12, .4, r_ - b_), step(.8, .92, r_))      # lo más vivo es casi blanco
# El cráter: donde lo caliente es una mancha grande. Las luces de ciudades son puntos y no cuentan.
core = step(.3, .5, blur(hot, 16)); core = np.maximum(core, step(.25, .45, blur(core, 26))); keep = hot * core
live = np.clip((R - far) / 3, 0, 1)
# Corteza: gris ceniza, con el dibujo de los continentes; las nubes pasan a humo.
ash = (lum ** .85)[..., None] * np.float32([.46, .37, .33]) * (.55 + .7 * noise(9))[..., None]
# Brasas en grietas finas y donde había ciudades.
vein = np.clip(1 - np.abs(noise(14) * 2 - 1) * 11, 0, 1) ** 2 * step(.42, .62, noise(5))
town = hot * (1 - core)
glow = np.clip(vein * .85 + town * .8, 0, 1); wide = blur(glow, 7)
burnt = ash + glow[..., None] * np.float32([1, .3, .05]) * .8 + wide[..., None] * np.float32([.85, .16, .02]) * .7
out = burnt * (1 - keep[..., None]) + c * keep[..., None]
# Atmósfera: el celeste pasa a naranja apagado, adentro y afuera del borde.
air = np.stack([np.maximum(g_, b_), np.maximum(g_, b_) * .42, np.maximum(g_, b_) * .14], -1) * .85
edge = np.exp(-np.abs(far - R) / 26) * step(.18, .5, b_ - r_)
halo = step(.02, .12, b_ - r_)[..., None] * step(R + 240, R + 40, far)[..., None]
out = out * live[..., None] + (c * (1 - halo) + air * .8 * halo) * (1 - live)[..., None]
out = out * (1 - edge[..., None]) + air * edge[..., None]
Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(f'{HERE}/../../resources/menu/planeta_roto.webp', quality=92, method=6)
