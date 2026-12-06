"""Renk uyumu hesabı.

Fikir: İki rengin uyumunu, renk çemberi (HSL: ton / doygunluk / parlaklık)
üzerindeki konumlarına bakarak 0 ile 1 arasında puanlarız.

  - Nötr renkler (siyah, beyaz, gri, bej, lacivert, kot mavisi, haki) her renkle
    iyi gider.
  - İki canlı renkte "ton farkı" (renk çemberindeki açı farkı) belirleyicidir:
      yakın ton   -> monokrom/analog -> uyumlu
      karşıt ton  -> tamamlayıcı     -> orta (biri baskın olmalı)
      arası       -> dağınık         -> düşük
  - Bir kombinde dörtten fazla değil, "üçten fazla" canlı renk varsa puan düşer.

Not: Bunlar sezgisel kurallardır (heuristic). Eşik değerleri denemelerle
ayarlanabilir; bu yüzden hepsi tek yerde ve açıklamalı tutuldu.
"""
from __future__ import annotations


def hex_to_rgb(hex_str: str) -> tuple[int, int, int]:
    h = hex_str.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def rgb_to_hex(r: int, g: int, b: int) -> str:
    return "#{:02X}{:02X}{:02X}".format(int(r), int(g), int(b))


def rgb_to_hsl(r: int, g: int, b: int) -> tuple[float, float, float]:
    """RGB (0-255) -> HSL. Dönüş: (ton 0-360, doygunluk 0-1, parlaklık 0-1)."""
    rr, gg, bb = r / 255.0, g / 255.0, b / 255.0
    mx, mn = max(rr, gg, bb), min(rr, gg, bb)
    l = (mx + mn) / 2.0
    d = mx - mn
    if d == 0:
        return 0.0, 0.0, l
    s = d / (1.0 - abs(2.0 * l - 1.0))
    if mx == rr:
        h = ((gg - bb) / d) % 6.0
    elif mx == gg:
        h = (bb - rr) / d + 2.0
    else:
        h = (rr - gg) / d + 4.0
    return h * 60.0, s, l


def hex_to_hsl(hex_str: str) -> tuple[float, float, float]:
    return rgb_to_hsl(*hex_to_rgb(hex_str))


def _is_navy(h: float, s: float, l: float) -> bool:
    return 205 <= h <= 255 and l < 0.30


def _is_denim(h: float, s: float, l: float) -> bool:
    return 200 <= h <= 225 and s <= 0.50 and 0.30 <= l <= 0.65


def _is_tan(h: float, s: float, l: float) -> bool:
    return 20 <= h <= 50 and s <= 0.60 and l >= 0.35


def _is_olive(h: float, s: float, l: float) -> bool:
    return 60 <= h <= 90 and s <= 0.40 and l <= 0.55


def is_neutral(h: float, s: float, l: float) -> bool:
    """Renk 'nötr' mü? (her renkle uyumlu sayılan renkler)"""
    if s < 0.15:                 # gri tonları, siyah, beyaz
        return True
    if l < 0.15 or l > 0.90:     # çok koyu / çok açık
        return True
    return _is_navy(h, s, l) or _is_denim(h, s, l) or _is_tan(h, s, l) or _is_olive(h, s, l)


def hue_distance(h1: float, h2: float) -> float:
    """Renk çemberinde iki ton arasındaki en kısa açı farkı (0-180)."""
    d = abs(h1 - h2)
    return min(d, 360.0 - d)


def pair_score(hex_a: str, hex_b: str) -> float:
    """İki rengin uyum puanı (0-1)."""
    ha, sa, la = hex_to_hsl(hex_a)
    hb, sb, lb = hex_to_hsl(hex_b)
    na, nb = is_neutral(ha, sa, la), is_neutral(hb, sb, lb)
    if na and nb:
        return 0.85               # iki nötr: dengeli
    if na or nb:
        return 0.90               # nötr + canlı: güvenli ve şık
    d = hue_distance(ha, hb)
    if d <= 15:
        return 0.90               # aynı ton (monokrom)
    if d <= 45:
        return 0.80               # yan yana tonlar (analog)
    if d <= 75:
        return 0.50
    if d < 150:
        return 0.40               # dağınık
    return 0.65                   # karşıt tonlar (tamamlayıcı)


def vivid_count(hexes: list[str]) -> int:
    return sum(1 for h in hexes if not is_neutral(*hex_to_hsl(h)))


def combo_color_score(hexes: list[str]) -> float:
    """Bir kombindeki tüm renk çiftlerinin ortalaması; fazla canlı renk cezalıdır."""
    n = len(hexes)
    if n < 2:
        return 1.0
    pairs = []
    for i in range(n):
        for j in range(i + 1, n):
            pairs.append(pair_score(hexes[i], hexes[j]))
    avg = sum(pairs) / len(pairs)
    if vivid_count(hexes) > 3:
        avg *= 0.6
    return avg


def color_name_tr(hex_str: str) -> str:
    """Rengin yaklaşık Türkçe adı (açıklama cümleleri için)."""
    h, s, l = hex_to_hsl(hex_str)
    if l > 0.90:
        return "beyaz"
    if s < 0.15:
        if l < 0.22:
            return "siyah"
        if l > 0.85:
            return "beyaz"
        return "gri"
    if l < 0.15:
        return "siyah"
    if _is_navy(h, s, l):
        return "lacivert"
    if _is_denim(h, s, l):
        return "kot mavisi"
    if _is_tan(h, s, l):
        return "bej" if l >= 0.65 else "kahverengi"
    if _is_olive(h, s, l):
        return "haki"
    if h < 15 or h >= 345:
        return "bordo" if l < 0.30 else "kırmızı"
    if h < 40:
        return "turuncu"
    if h < 70:
        return "sarı"
    if h < 165:
        return "yeşil"
    if h < 200:
        return "turkuaz"
    if h < 250:
        return "mavi"
    if h < 290:
        return "mor"
    return "pembe"
