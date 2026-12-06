"""4. adım: Modeli KENDİ telefon fotoğraflarınla test et.

Neden önemli? Kaggle fotoğrafları stüdyo/manken çekimi; senin fotoğrafların ise
yatağa serilmiş veya askıdaki kıyafetler. Bu fark (domain gap) doğruluğu düşürebilir.
Gerçek başarıyı ancak kendi fotoğraflarınla ölçersin; raporda bunu yaz.

Kullanım:
  own_photos/ altındaki klasörlere fotoğrafları koy (klasör adı = doğru kategori):
     own_photos/top/, own_photos/pants/, own_photos/shoes/ ...
  Sonra:   python 04_test_own_photos.py
"""
import numpy as np
import tensorflow as tf
from PIL import Image

import config

EXTS = {".jpg", ".jpeg", ".png", ".webp"}


def main():
    model = tf.keras.models.load_model(config.KERAS_MODEL_PATH)
    total = correct = 0
    per_class = {}
    for cls in config.CLASSES:
        folder = config.OWN_PHOTOS_DIR / cls
        if not folder.exists():
            continue
        for p in sorted(folder.iterdir()):
            if p.suffix.lower() not in EXTS:
                continue
            img = Image.open(p).convert("RGB").resize((config.IMG_SIZE, config.IMG_SIZE))
            x = np.asarray(img, dtype=np.float32)[None, ...]
            pred = config.CLASSES[int(np.argmax(model.predict(x, verbose=0)))]
            total += 1
            ok = pred == cls
            correct += int(ok)
            c = per_class.setdefault(cls, [0, 0])
            c[0] += int(ok)
            c[1] += 1
            if not ok:
                print(f"YANLIŞ: {p.name}  gerçek={cls}  tahmin={pred}")
    if total == 0:
        print("Hiç fotoğraf bulunamadı. own_photos/<kategori>/ klasörlerine fotoğraf ekle.")
        return
    print(f"\nGenel doğruluk: {correct}/{total} = {correct / total:.1%}")
    for cls, (ok, n) in sorted(per_class.items()):
        print(f"  {cls:13s} {ok}/{n}")


if __name__ == "__main__":
    main()
