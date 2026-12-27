"""Le grain du papier autour de l'image (shaders/cadre.gdshader), tiré d'avance : un hasard par petit carreau.
Le téléphone n'a plus qu'à le lire, au lieu de le recalculer à chaque point de l'écran.
    python3 atelier/interface_grain.py"""
import numpy as np
from PIL import Image

L, H = 544, 800
x, y = np.meshgrid(np.arange(L, dtype=np.float32), np.arange(H, dtype=np.float32))
q = np.stack([x, y, x], -1) * np.float32(0.1031)
q -= np.floor(q)
q += (q * (q[..., [1, 2, 0]] + np.float32(33.33))).sum(-1, keepdims=True)
g = (q[..., 0] + q[..., 1]) * q[..., 2]
g -= np.floor(g)
Image.fromarray((g * 255 + 0.5).astype(np.uint8)).save("textures/grain.png")
