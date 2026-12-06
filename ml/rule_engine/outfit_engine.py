"""Kombin öneri motoru.

Akış (sunumdaki 4. slayt):
  1) ÜRET   : dolaptaki parçalardan tüm olası kombinleri çıkar
  2) ELE    : hava durumuna uymayanları çıkar
  3) PUANLA : renk + etkinlik + hava + çeşitlilik
  4) SEÇ    : birbirinden farklı en iyi 3 kombini sun

Kombin tipleri:  (üst + alt + ayakkabı)  veya  (elbise + ayakkabı)
Soğukta isteğe bağlı olarak bir dış giyim (ceket/mont) eklenir.

Puan = 100 * (0.5*renk + 0.2*etkinlik + 0.2*hava + 0.1*çeşitlilik)
Ağırlıklar WEIGHTS içinde; denemelerle ayarlanabilir.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from datetime import datetime, timedelta
from typing import Optional

from .color_harmony import color_name_tr, combo_color_score, hex_to_hsl, is_neutral

CATEGORIES = ["top", "sweater", "pants", "skirt_shorts", "dress", "outerwear", "shoes"]

CATEGORY_TR = {
    "top": "üst", "sweater": "kazak", "pants": "pantolon", "skirt_shorts": "etek/şort",
    "dress": "elbise", "outerwear": "ceket/mont", "shoes": "ayakkabı",
}

# Her parçanın "sıcak tutma" değeri. Toplam, havaya göre ideal değerle karşılaştırılır.
WARMTH = {
    "top": 1.0, "sweater": 2.5, "pants": 2.0, "skirt_shorts": 1.0,
    "dress": 1.5, "outerwear": 2.5, "shoes": 0.0,
}

USAGES = ["Günlük", "Resmi", "Spor"]

WEIGHTS = {"color": 0.5, "usage": 0.2, "weather": 0.2, "variety": 0.1}

TOPS = {"top", "sweater"}
BOTTOMS = {"pants", "skirt_shorts"}


@dataclass
class ClothingItem:
    id: int
    category: str
    color_hex: str
    usage: str = "Günlük"
    wear_count: int = 0
    last_worn: Optional[datetime] = None


@dataclass
class OutfitSuggestion:
    items: list
    total: float
    color_score: float
    usage_score: float
    weather_score: float
    variety_score: float
    explanation: str
    wear_sum: int = 0
    id_key: str = ""

    @property
    def display_score(self) -> int:
        return int(round(self.total))


# ---------------------------------------------------------------- 1) ÜRET
def generate_candidates(items: list) -> list:
    tops = [i for i in items if i.category in TOPS]
    bottoms = [i for i in items if i.category in BOTTOMS]
    dresses = [i for i in items if i.category == "dress"]
    shoes = [i for i in items if i.category == "shoes"]
    outers = [i for i in items if i.category == "outerwear"]

    base = []
    for shoe in shoes:
        for t in tops:
            for b in bottoms:
                base.append([t, b, shoe])
        for d in dresses:
            base.append([d, shoe])

    result = list(base)                      # dış giyimsiz hali
    for combo in base:                       # dış giyimli halleri
        for o in outers:
            result.append(combo + [o])
    return result


# ------------------------------------------------------------------ 2) ELE
def is_eliminated(combo: list, temp: float, has_outerwear: bool) -> bool:
    cats = {i.category for i in combo}
    if temp >= 24 and (cats & {"sweater", "outerwear"}):
        return True                          # sıcakta kazak / mont olmaz
    if temp < 12 and "skirt_shorts" in cats:
        return True                          # soğukta şort / etek olmaz
    if temp < 10 and has_outerwear and "outerwear" not in cats:
        return True                          # çok soğukta, elde varsa dış giyim şart
    return False


# ---------------------------------------------------------------- 3) PUANLA
def ideal_warmth(temp: float) -> float:
    """Sıcaklığa göre ideal toplam 'sıcak tutma' değeri (2 ile 9 arasında)."""
    return min(9.0, max(2.0, 2.0 + (26.0 - temp) * 0.25))


def weather_score(combo: list, temp: float) -> float:
    warmth = sum(WARMTH[i.category] for i in combo)
    return 1.0 - min(abs(warmth - ideal_warmth(temp)) / 4.0, 1.0)


def usage_score(combo: list, event: str) -> float:
    vals = []
    for it in combo:
        if it.usage == event:
            vals.append(1.0)
        elif it.usage == "Günlük":
            vals.append(0.5)                 # "Günlük" parçalar çoğu yerde idare eder
        else:
            vals.append(0.0)
    return sum(vals) / len(vals)


def variety_score(combo: list, now: datetime) -> float:
    """Son 3 günde giyilen parça oranı ne kadar azsa o kadar iyi."""
    recent = 0
    for it in combo:
        if it.last_worn is not None and (now - it.last_worn) < timedelta(days=3):
            recent += 1
    return 1.0 - recent / len(combo)


def _join_tr(parts: list) -> str:
    if len(parts) == 1:
        return parts[0]
    return ", ".join(parts[:-1]) + " ve " + parts[-1]


def _explain(combo, color_s, usage_s, weather_s, temp, event) -> str:
    names = [f"{color_name_tr(i.color_hex)} {CATEGORY_TR[i.category]}" for i in combo]
    names[0] = names[0][:1].upper() + names[0][1:]
    hexes = [i.color_hex for i in combo]
    vivid = sum(1 for h in hexes if not is_neutral(*hex_to_hsl(h)))

    if vivid == 0:
        color_txt = "Nötr renkler birbiriyle uyumlu."
    elif vivid == 1:
        color_txt = "Tek canlı renk var, diğerleri nötr olduğu için denge iyi."
    elif color_s >= 0.75:
        color_txt = "Canlı renkler yakın tonlarda olduğu için uyumlu."
    elif color_s >= 0.55:
        color_txt = "Canlı renkler orta düzeyde uyumlu."
    else:
        color_txt = "Birden fazla canlı renk var, uyum düşük."

    warmth = sum(WARMTH[i.category] for i in combo)
    if weather_s >= 0.75:
        weather_txt = f"{temp:.0f}°C için uygun."
    elif warmth > ideal_warmth(temp):
        weather_txt = f"{temp:.0f}°C için biraz kalın."
    else:
        weather_txt = f"{temp:.0f}°C için biraz ince."

    if usage_s >= 0.99:
        usage_txt = f"'{event}' kullanıma uygun."
    elif usage_s >= 0.5:
        usage_txt = f"'{event}' için kısmen uygun."
    else:
        usage_txt = f"'{event}' için pek uygun değil."

    return f"{_join_tr(names)}. {color_txt} {weather_txt} {usage_txt}"


def score_combo(combo: list, temp: float, event: str, now: datetime,
                weights: dict = None) -> OutfitSuggestion:
    w = weights or WEIGHTS
    c = combo_color_score([i.color_hex for i in combo])
    u = usage_score(combo, event)
    wt = weather_score(combo, temp)
    v = variety_score(combo, now)
    total = 100.0 * (w["color"] * c + w["usage"] * u + w["weather"] * wt + w["variety"] * v)
    return OutfitSuggestion(
        items=combo, total=total, color_score=c, usage_score=u, weather_score=wt,
        variety_score=v, explanation=_explain(combo, c, u, wt, temp, event),
        wear_sum=sum(i.wear_count for i in combo),
        id_key=",".join(str(i) for i in sorted(it.id for it in combo)),
    )


# ------------------------------------------------------------------ 4) SEÇ
def _overlap(a: OutfitSuggestion, b: OutfitSuggestion) -> int:
    ids_a = {i.id for i in a.items}
    return sum(1 for i in b.items if i.id in ids_a)


def _sort_key(s: OutfitSuggestion):
    # Tam sıralama: puan (çoktan aza), eşitlikte az giyilenler, sonra kimlik
    return (-s.total, s.wear_sum, s.id_key)


def select_diverse(scored: list, count: int = 3) -> list:
    """En iyi kombinleri seç ama birbirinin neredeyse aynısı olmasınlar."""
    chosen = []
    for s in scored:
        if len(chosen) >= count:
            break
        if all(_overlap(c, s) <= 1 for c in chosen):
            chosen.append(s)
    if len(chosen) < count:                  # yeterli farklı kombin yoksa kalanlardan doldur
        for s in scored:
            if len(chosen) >= count:
                break
            if not any(s is c for c in chosen):
                chosen.append(s)
    chosen.sort(key=_sort_key)
    return chosen


def suggest(items: list, temp: float, event: str, now: datetime = None,
            count: int = 3, weights: dict = None) -> list:
    now = now or datetime.now()
    has_outer = any(i.category == "outerwear" for i in items)
    candidates = [c for c in generate_candidates(items) if not is_eliminated(c, temp, has_outer)]
    scored = [score_combo(c, temp, event, now, weights) for c in candidates]
    scored.sort(key=_sort_key)
    return select_diverse(scored, count)


def missing_hint(items: list) -> Optional[str]:
    cats = {i.category for i in items}
    if "shoes" not in cats:
        return "Önce en az bir ayakkabı ekle."
    has_pair = bool(cats & TOPS) and bool(cats & BOTTOMS)
    if "dress" not in cats and not has_pair:
        return "Kombin için en az bir üst ve bir alt (ya da bir elbise) ekle."
    return None
