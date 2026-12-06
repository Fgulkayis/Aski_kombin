"""Kural motoru testleri.

Çalıştırma (ml/ klasöründen):
    python -m unittest rule_engine.test_rule_engine -v
"""
import unittest
from datetime import datetime, timedelta

import numpy as np

from .color_harmony import (color_name_tr, combo_color_score, hex_to_hsl, hue_distance,
                            is_neutral, pair_score, rgb_to_hsl, vivid_count)
from .dominant_color import dominant_color_from_pixels
from .outfit_engine import (ClothingItem, generate_candidates, ideal_warmth, missing_hint,
                            suggest, weather_score)

NAVY, BEIGE, JEAN, BLACK, WHITE, GRAY = "#1F3A5F", "#D9C3A5", "#5B84B1", "#2B2B2B", "#FFFFFF", "#9AA0A6"
CAMEL, OLIVE = "#B5835A", "#7A8450"
MUSTARD, PINK, MINT, RED, LILAC, ROSE = "#E0A526", "#F48FB1", "#5CC9A7", "#C0392B", "#B8A1F0", "#E8467C"
NOW = datetime(2026, 12, 1, 9, 0)


def synthetic_pixels(size, bg, fg, rect):
    """size x size görüntü: arka plan bg, içinde fg renkli dikdörtgen (r0,r1,c0,c1)."""
    arr = np.zeros((size, size, 3), dtype=np.int64)
    arr[:, :] = bg
    r0, r1, c0, c1 = rect
    arr[r0:r1, c0:c1] = fg
    return arr.reshape(-1, 3)


class ColorTests(unittest.TestCase):
    def test_neutral_colors(self):
        for c in (NAVY, BLACK, WHITE, BEIGE, JEAN, GRAY, CAMEL, OLIVE):
            self.assertTrue(is_neutral(*hex_to_hsl(c)), c)

    def test_vivid_colors(self):
        for c in (MUSTARD, PINK, MINT, RED, LILAC, ROSE):
            self.assertFalse(is_neutral(*hex_to_hsl(c)), c)

    def test_hsl_known_values(self):
        h, s, l = rgb_to_hsl(255, 0, 0)
        self.assertAlmostEqual(h, 0.0)
        self.assertAlmostEqual(s, 1.0)
        self.assertAlmostEqual(l, 0.5)

    def test_hue_distance_wraps(self):
        self.assertAlmostEqual(hue_distance(350, 10), 20.0)

    def test_pair_scores(self):
        self.assertAlmostEqual(pair_score(NAVY, BEIGE), 0.85)     # nötr + nötr
        self.assertAlmostEqual(pair_score(NAVY, MUSTARD), 0.90)   # nötr + canlı
        self.assertAlmostEqual(pair_score(RED, ROSE), 0.80)       # yan yana tonlar
        self.assertAlmostEqual(pair_score(RED, MINT), 0.65)       # karşıt tonlar
        self.assertAlmostEqual(pair_score(RED, LILAC), 0.40)      # dağınık

    def test_pair_score_is_symmetric(self):
        self.assertAlmostEqual(pair_score(RED, MINT), pair_score(MINT, RED))

    def test_too_many_vivid_colors_penalized(self):
        four = [RED, MINT, LILAC, MUSTARD]
        self.assertEqual(vivid_count(four), 4)
        raw = np.mean([pair_score(a, b) for i, a in enumerate(four) for b in four[i + 1:]])
        self.assertAlmostEqual(combo_color_score(four), raw * 0.6)

    def test_color_names(self):
        self.assertEqual(color_name_tr(NAVY), "lacivert")
        self.assertEqual(color_name_tr(BLACK), "siyah")
        self.assertEqual(color_name_tr(WHITE), "beyaz")
        self.assertEqual(color_name_tr(BEIGE), "bej")
        self.assertEqual(color_name_tr(JEAN), "kot mavisi")
        self.assertEqual(color_name_tr(MUSTARD), "sarı")
        self.assertEqual(color_name_tr(PINK), "pembe")


class DominantColorTests(unittest.TestCase):
    def _dist(self, hex_a, hex_b):
        a = [int(hex_a[i:i + 2], 16) for i in (1, 3, 5)]
        b = [int(hex_b[i:i + 2], 16) for i in (1, 3, 5)]
        return max(abs(x - y) for x, y in zip(a, b))

    def test_navy_shirt_on_white_background(self):
        px = synthetic_pixels(64, (255, 255, 255), (31, 58, 95), (14, 56, 16, 48))
        self.assertLessEqual(self._dist(dominant_color_from_pixels(px, 64), NAVY), 2)

    def test_pink_shirt_on_gray_background(self):
        px = synthetic_pixels(64, (200, 200, 200), (244, 143, 177), (14, 56, 16, 48))
        self.assertLessEqual(self._dist(dominant_color_from_pixels(px, 64), PINK), 2)

    def test_white_shirt_on_white_background_falls_back_to_all_pixels(self):
        px = synthetic_pixels(64, (255, 255, 255), (255, 255, 255), (14, 56, 16, 48))
        self.assertLessEqual(self._dist(dominant_color_from_pixels(px, 64), WHITE), 2)

    def test_deterministic(self):
        px = synthetic_pixels(64, (255, 255, 255), (31, 58, 95), (14, 56, 16, 48))
        self.assertEqual(dominant_color_from_pixels(px, 64), dominant_color_from_pixels(px, 64))


def wardrobe():
    return [
        ClothingItem(1, "top", NAVY), ClothingItem(2, "top", WHITE), ClothingItem(3, "top", MUSTARD),
        ClothingItem(4, "sweater", GRAY),
        ClothingItem(5, "pants", BEIGE), ClothingItem(6, "pants", JEAN), ClothingItem(7, "pants", BLACK, "Resmi"),
        ClothingItem(8, "skirt_shorts", JEAN),
        ClothingItem(9, "dress", LILAC),
        ClothingItem(10, "shoes", WHITE), ClothingItem(11, "shoes", BLACK, "Resmi"),
        ClothingItem(12, "outerwear", CAMEL),
    ]


class EngineTests(unittest.TestCase):
    def test_candidate_count(self):
        items = [i for i in wardrobe() if i.category != "outerwear"]
        # üst(3)+kazak(1)=4 üst, 3 pantolon+1 şort=4 alt, 2 ayakkabı -> 4*4*2=32 ; elbise*ayakkabı=2
        self.assertEqual(len(generate_candidates(items)), 34)

    def test_ideal_warmth_and_weather_score(self):
        self.assertAlmostEqual(ideal_warmth(30), 2.0)       # alt sınır
        self.assertAlmostEqual(ideal_warmth(18), 4.0)
        self.assertAlmostEqual(ideal_warmth(10), 6.0)
        self.assertAlmostEqual(ideal_warmth(-20), 9.0)      # üst sınır
        items = {i.id: i for i in wardrobe()}
        combo = [items[1], items[5], items[10]]              # üst(1)+pantolon(2)+ayakkabı(0)=3
        self.assertAlmostEqual(weather_score(combo, 22), 1.0)    # ideal 3
        self.assertAlmostEqual(weather_score(combo, 10), 0.25)   # ideal 6 -> 1 - 3/4

    def test_hot_weather_has_no_sweater_or_outerwear(self):
        for s in suggest(wardrobe(), 30, "Günlük", NOW, count=10):
            cats = {i.category for i in s.items}
            self.assertFalse(cats & {"sweater", "outerwear"})

    def test_cold_weather_has_no_shorts_and_requires_outerwear(self):
        res = suggest(wardrobe(), 5, "Günlük", NOW, count=10)
        self.assertTrue(res)
        for s in res:
            cats = {i.category for i in s.items}
            self.assertNotIn("skirt_shorts", cats)
            self.assertIn("outerwear", cats)

    def test_scores_in_range_and_sorted(self):
        res = suggest(wardrobe(), 18, "Günlük", NOW, count=3)
        self.assertEqual(len(res), 3)
        for s in res:
            self.assertTrue(0.0 <= s.total <= 100.0)
        self.assertEqual([s.total for s in res], sorted((s.total for s in res), reverse=True))

    def test_results_are_diverse(self):
        res = suggest(wardrobe(), 18, "Günlük", NOW, count=3)
        for i in range(len(res)):
            for j in range(i + 1, len(res)):
                shared = {x.id for x in res[i].items} & {x.id for x in res[j].items}
                self.assertLessEqual(len(shared), 1)

    def test_recently_worn_items_lower_variety_score(self):
        fresh = suggest(wardrobe(), 18, "Günlük", NOW, count=1)[0]
        worn = wardrobe()
        for it in worn:
            if it.id in {i.id for i in fresh.items}:
                it.last_worn = NOW - timedelta(days=1)
        after = [s for s in suggest(worn, 18, "Günlük", NOW, count=50)
                 if s.id_key == fresh.id_key]
        self.assertTrue(after)
        self.assertAlmostEqual(after[0].variety_score, 0.0)
        self.assertLess(after[0].total, fresh.total)

    def test_deterministic(self):
        a = suggest(wardrobe(), 18, "Günlük", NOW)
        b = suggest(wardrobe(), 18, "Günlük", NOW)
        self.assertEqual([s.id_key for s in a], [s.id_key for s in b])

    def test_missing_hint(self):
        self.assertIsNotNone(missing_hint([ClothingItem(1, "top", NAVY)]))                     # ayakkabı yok
        self.assertIsNotNone(missing_hint([ClothingItem(1, "top", NAVY), ClothingItem(2, "shoes", WHITE)]))
        self.assertIsNone(missing_hint(wardrobe()))


if __name__ == "__main__":
    unittest.main()
