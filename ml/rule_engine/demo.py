"""Kural motorunu telefon olmadan dene.

Çalıştırma (ml/ klasöründen):
    python -m rule_engine.demo
"""
from datetime import datetime

from .outfit_engine import ClothingItem, suggest

NOW = datetime(2026, 12, 1, 9, 0)

# Örnek bir dolap (renkler sunumdaki örneklerle aynı)
WARDROBE = [
    ClothingItem(1, "top", "#1F3A5F"),                       # lacivert tişört
    ClothingItem(2, "top", "#FFFFFF"),                       # beyaz tişört
    ClothingItem(3, "top", "#E0A526"),                       # hardal tişört
    ClothingItem(4, "top", "#F48FB1"),                       # pembe tişört
    ClothingItem(5, "sweater", "#9AA0A6", "Günlük"),         # gri kazak
    ClothingItem(6, "pants", "#D9C3A5"),                     # bej pantolon
    ClothingItem(7, "pants", "#5B84B1"),                     # kot pantolon
    ClothingItem(8, "pants", "#2B2B2B", "Resmi"),            # siyah pantolon
    ClothingItem(9, "skirt_shorts", "#5B84B1"),              # kot şort
    ClothingItem(10, "dress", "#B8A1F0"),                    # mor elbise
    ClothingItem(11, "shoes", "#FFFFFF", "Günlük"),          # beyaz spor ayakkabı
    ClothingItem(12, "shoes", "#2B2B2B", "Resmi"),           # siyah ayakkabı
    ClothingItem(13, "outerwear", "#B5835A"),                # camel ceket
]


def show(temp: float, event: str) -> None:
    print(f"\n=== {temp:.0f}°C, etkinlik: {event} ===")
    results = suggest(WARDROBE, temp, event, NOW)
    if not results:
        print("Uygun kombin bulunamadı.")
    for n, s in enumerate(results, 1):
        ids = ", ".join(f"{i.category}#{i.id}" for i in s.items)
        print(f"{n}. Uyum {s.display_score}/100  [{ids}]")
        print(f"   renk={s.color_score:.2f} etkinlik={s.usage_score:.2f} "
              f"hava={s.weather_score:.2f} çeşitlilik={s.variety_score:.2f}")
        print(f"   {s.explanation}")


if __name__ == "__main__":
    show(18, "Günlük")
    show(6, "Günlük")
    show(29, "Günlük")
    show(18, "Resmi")
