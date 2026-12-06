"""The icon's dark outline and its halving, on pictures as numpy arrays: height x width x RGBA, straight alpha.

Both work on premultiplied colour, so a half-transparent edge keeps no dark or light fringe.
"""
from __future__ import annotations

import numpy as np


def _grown(alpha: np.ndarray, radius: int) -> np.ndarray:
    """Each pixel takes the largest alpha within a disc of `radius` pixels round it."""
    height, width = alpha.shape
    padded = np.pad(alpha, radius)
    grown = np.zeros_like(alpha)
    for dy in range(-radius, radius + 1):
        for dx in range(-radius, radius + 1):
            if dx * dx + dy * dy <= radius * radius + radius / 2:
                grown = np.maximum(grown, padded[radius + dy:radius + dy + height, radius + dx:radius + dx + width])
    return grown


def _straight(premultiplied: np.ndarray, alpha: np.ndarray) -> np.ndarray:
    """Colour back from premultiplied, black where nothing shows, with the alpha after it."""
    rgb = np.divide(premultiplied, alpha, out=np.zeros_like(premultiplied), where=alpha > 0)
    return np.concatenate([rgb, alpha], axis=2)


def outlined(rgba: np.ndarray, radius: int, colour) -> np.ndarray:
    """The picture over a ring of `colour`: its alpha grown by a disc of `radius` pixels."""
    alpha = rgba[..., 3:4]
    ring = _grown(rgba[..., 3], radius)[..., None] * (1 - alpha)
    ink = np.asarray(colour, dtype=rgba.dtype)
    return _straight(rgba[..., :3] * alpha + ink * ring, alpha + ring)


def halved(rgba: np.ndarray) -> np.ndarray:
    """Each 2 x 2 square of pixels averaged into one."""
    height, width, _ = rgba.shape
    if height % 2 or width % 2:
        raise ValueError(f"a picture of {width} x {height} pixels cannot be halved")
    alpha = rgba[..., 3:4]
    premultiplied = np.concatenate([rgba[..., :3] * alpha, alpha], axis=2)
    mean = premultiplied.reshape(height // 2, 2, width // 2, 2, 4).mean(axis=(1, 3))
    return _straight(mean[..., :3], mean[..., 3:4])
