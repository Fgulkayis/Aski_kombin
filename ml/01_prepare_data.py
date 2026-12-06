"""1. adım: Kaggle verisini bizim 7 kategoriye göre hazırla.

Ne yapar?
  - styles.csv dosyasını okur (bozuk satırları atlar)
  - articleType'ı 7 kategoriye eşler, diğerlerini atar
  - Resmi gerçekten var olan satırları tutar
  - Her kategoriden en fazla MAX_PER_CLASS örnek alır (dengeli veri)
  - train / val / test olarak ayırır ve CSV olarak kaydeder

Çalıştırma:   python 01_prepare_data.py
"""
import os
import sys

import pandas as pd
from sklearn.model_selection import train_test_split

import config


def find_styles_csv(root):
    found = list(root.rglob("styles.csv"))
    return found[0] if found else None


def find_images_dir(root):
    for p in root.rglob("images"):
        if p.is_dir():
            return p
    return None


def prepare(styles_csv, images_dir, out_dir):
    # on_bad_lines='skip': Bu CSV'de virgül içeren bozuk satırlar var; atlıyoruz.
    df = pd.read_csv(styles_csv, on_bad_lines="skip")
    print(f"styles.csv: {len(df)} satır okundu")

    df["label"] = df["articleType"].map(config.ARTICLE_TO_CLASS)
    df = df.dropna(subset=["label"]).copy()
    print(f"Kategorisi bilinen ürün sayısı: {len(df)}")

    df["path"] = df["id"].astype(int).astype(str).map(lambda i: str(images_dir / f"{i}.jpg"))
    exists = df["path"].map(os.path.exists)
    missing = int((~exists).sum())
    if missing:
        print(f"Uyarı: {missing} ürünün resmi bulunamadı, atıldı.")
    df = df[exists]

    # Sınıf başına üst sınır
    # (groupby.apply yerine döngü: pandas sürümleri arasında davranışı değişmiyor)
    parts = []
    for _, g in df.groupby("label"):
        parts.append(g.sample(min(len(g), config.MAX_PER_CLASS), random_state=config.SEED))
    df = pd.concat(parts)[["path", "label"]].reset_index(drop=True)

    # Eğitim / doğrulama / test (sınıf oranları korunur: stratify)
    train_val, test = train_test_split(
        df, test_size=config.TEST_RATIO, stratify=df["label"], random_state=config.SEED)
    val_share = config.VAL_RATIO / (1 - config.TEST_RATIO)
    train, val = train_test_split(
        train_val, test_size=val_share, stratify=train_val["label"], random_state=config.SEED)

    out_dir.mkdir(parents=True, exist_ok=True)
    for name, part in (("train", train), ("val", val), ("test", test)):
        part.to_csv(out_dir / f"{name}.csv", index=False)

    print("\nSınıf dağılımı (train):")
    print(train["label"].value_counts().sort_index().to_string())
    print(f"\nToplam: train={len(train)}  val={len(val)}  test={len(test)}")
    print(f"CSV'ler kaydedildi: {out_dir}")
    return train, val, test


if __name__ == "__main__":
    csv = find_styles_csv(config.RAW_DIR)
    imgs = find_images_dir(config.RAW_DIR)
    if csv is None or imgs is None:
        print(f"HATA: {config.RAW_DIR} içinde styles.csv ve images/ bulunamadı.\n"
              "Kaggle'dan 'Fashion Product Images Dataset' zip'ini indirip bu klasöre aç.")
        sys.exit(1)
    prepare(csv, imgs, config.PREPARED_DIR)
