"""Tüm ML betiklerinin ortak ayarları.

Tek yerde tutuyoruz ki bir şeyi değiştirmek istediğinde (ör. görüntü boyutu)
dört dosyayı birden düzenlemek zorunda kalma.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent

# --- Veri setinin yeri -------------------------------------------------------
# Kaggle'dan indirdiğin "Fashion Product Images Dataset" zip'ini bu klasöre aç:
#   ml/data/raw/   (içinde styles.csv ve images/ klasörü olmalı; alt klasörde olsa da bulunur)
RAW_DIR = ROOT / "data" / "raw"
PREPARED_DIR = ROOT / "data" / "prepared"      # 01 betiğinin çıktısı (CSV'ler)
OUTPUT_DIR = ROOT / "outputs"                  # eğitilmiş model, grafikler
OWN_PHOTOS_DIR = ROOT / "own_photos"           # kendi telefonla çektiğin test fotoğrafları

# --- Kategoriler -------------------------------------------------------------
# DİKKAT: Sıra ALFABETİK olmalı. Keras, klasör/etiket sırasını alfabetik alır ve
# mobil uygulamadaki labels.txt de aynı sırada olmalı. Karışırsa model "pantolon"
# der, uygulama "ayakkabı" yazar.
CLASSES = ["dress", "outerwear", "pants", "shoes", "skirt_shorts", "sweater", "top"]

# Kaggle'daki articleType -> bizim 7 kategori. Listede olmayan türler (çanta, saat,
# takı, iç çamaşırı vb.) uygulamamızın kapsamı dışında olduğu için atılır.
ARTICLE_TO_CLASS = {
    # üst
    "Tshirts": "top", "Shirts": "top", "Tops": "top", "Tunics": "top", "Kurtas": "top",
    # kazak
    "Sweaters": "sweater", "Sweatshirts": "sweater",
    # alt
    "Jeans": "pants", "Trousers": "pants", "Track Pants": "pants", "Leggings": "pants",
    "Capris": "pants", "Jeggings": "pants", "Churidar": "pants", "Patiala": "pants",
    "Skirts": "skirt_shorts", "Shorts": "skirt_shorts",
    # elbise
    "Dresses": "dress", "Jumpsuit": "dress",
    # dış giyim
    "Jackets": "outerwear", "Blazers": "outerwear", "Waistcoat": "outerwear",
    "Rain Jacket": "outerwear", "Nehru Jackets": "outerwear",
    # ayakkabı
    "Casual Shoes": "shoes", "Sports Shoes": "shoes", "Formal Shoes": "shoes",
    "Heels": "shoes", "Flats": "shoes", "Sandals": "shoes", "Flip Flops": "shoes",
    "Boots": "shoes", "Sneakers": "shoes",
}

# --- Eğitim ayarları ---------------------------------------------------------
IMG_SIZE = 224              # MobileNetV2'nin beklediği boyut
BATCH_SIZE = 32
MAX_PER_CLASS = 3000        # çok kalabalık sınıfları (ör. Tshirts) kısıtlar -> dengeli veri
VAL_RATIO = 0.15
TEST_RATIO = 0.15
SEED = 42

EPOCHS_HEAD = 5             # 1. aşama: sadece yeni eklenen katman eğitilir
EPOCHS_FINE = 5             # 2. aşama: son katmanlar da hafifçe eğitilir
FINE_TUNE_LAST_LAYERS = 30
LR_HEAD = 1e-3
LR_FINE = 1e-5

# --- Çıktı dosyaları ---------------------------------------------------------
KERAS_MODEL_PATH = OUTPUT_DIR / "aski_model.keras"
TFLITE_MODEL_PATH = OUTPUT_DIR / "aski_model.tflite"
LABELS_PATH = OUTPUT_DIR / "labels.txt"
MOBILE_MODEL_DIR = ROOT.parent / "mobile" / "assets" / "model"
