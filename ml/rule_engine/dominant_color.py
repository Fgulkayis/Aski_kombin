"""Kıyafetin baskın rengini bulma (k-means).

Neden k-means? Bir fotoğrafta yüzlerce farklı ton vardır; kıyafetin "tek bir
rengini" bulmak için benzer pikselleri k gruba ayırır, en kalabalık grubun
ortalamasını alırız.

Arka plan sorunu: Kullanıcı kıyafeti düz bir zeminde çeker. Bu yüzden
  1) görüntünün kenarlarından "arka plan rengi" tahmin edilir,
  2) ortadaki bölgeden arka plana yakın pikseller atılır,
  3) kalan piksellere k-means uygulanır.
Eğer neredeyse hiç piksel kalmazsa (ör. beyaz zeminde beyaz tişört) tüm orta
bölge kullanılır.

Bu dosya Dart'taki lib/engine/dominant_color.dart ile aynı adımları izler.
"""
from __future__ import annotations

import numpy as np

from .color_harmony import rgb_to_hex

SIZE = 64            # görüntü 64x64'e küçültülür (hız için yeterli)
K = 3                # küme sayısı
ITERS = 12           # k-means yineleme sayısı (sabit: sonuç deterministik)
BG_DISTANCE = 40.0   # arka plana bu kadar yakın pikseller atılır (RGB uzaklığı)


def dominant_color_from_pixels(pixels, size: int = SIZE, k: int = K, iters: int = ITERS) -> str:
    """pixels: size*size adet [r,g,b]; satır satır (indeks = y*size + x)."""
    px = np.asarray(pixels, dtype=np.float64).reshape(size, size, 3)

    # 1) Arka plan rengi: kenar şeritlerinin ortalaması
    m = int(round(size * 0.08))
    border = np.zeros((size, size), dtype=bool)
    border[:m, :] = True
    border[size - m:, :] = True
    border[:, :m] = True
    border[:, size - m:] = True
    bg = px[border].mean(axis=0)

    # 2) Orta bölge (%20 - %80) ve arka plandan uzak pikseller
    lo, hi = int(round(size * 0.2)), int(round(size * 0.8))
    center = px[lo:hi, lo:hi].reshape(-1, 3)
    dist = np.sqrt(((center - bg) ** 2).sum(axis=1))
    cand = center[dist >= BG_DISTANCE]
    if len(cand) < 0.05 * len(center):
        cand = center

    # 3) k-means (başlangıç merkezleri parlaklığa göre eşit aralıklı seçilir)
    k = min(k, len(cand))
    lum = 0.299 * cand[:, 0] + 0.587 * cand[:, 1] + 0.114 * cand[:, 2]
    order = np.argsort(lum, kind="stable")
    sorted_px = cand[order]
    n = len(sorted_px)
    centers = np.array([sorted_px[int((i + 0.5) / k * n)] for i in range(k)], dtype=np.float64)

    for _ in range(iters):
        d = ((cand[:, None, :] - centers[None, :, :]) ** 2).sum(axis=2)
        labels = d.argmin(axis=1)
        for j in range(k):
            mask = labels == j
            if mask.any():
                centers[j] = cand[mask].mean(axis=0)

    d = ((cand[:, None, :] - centers[None, :, :]) ** 2).sum(axis=2)
    labels = d.argmin(axis=1)
    counts = np.bincount(labels, minlength=k)
    best = int(counts.argmax())
    r, g, b = [int(round(v)) for v in centers[best]]
    return rgb_to_hex(r, g, b)


def dominant_color(image) -> str:
    """PIL görüntüsünden baskın renk (hex)."""
    small = image.convert("RGB").resize((SIZE, SIZE))
    return dominant_color_from_pixels(np.asarray(small).reshape(-1, 3), SIZE)
