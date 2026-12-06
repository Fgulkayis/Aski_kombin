"""2. adım: MobileNetV2 ile kıyafet kategorisi modelini eğit (transfer öğrenme).

Fikir: MobileNetV2, ImageNet'te milyonlarca resimle önceden eğitilmiş küçük bir ağ.
Kenar, doku, şekil gibi genel görsel bilgiyi zaten biliyor. Biz üstüne 7 çıkışlı
küçük bir katman ekleyip "kıyafet kategorisi" için ince ayar yapıyoruz.

İki aşama:
  1) Ana ağ donuk; sadece yeni katman eğitilir (hızlı, güvenli)
  2) Ana ağın son ~30 katmanı açılır, çok küçük öğrenme hızıyla eğitilir

Modelin içine Rescaling katmanı gömülü: uygulama piksel değerlerini 0-255 olarak
verir, model kendisi -1..1 aralığına çevirir. Böylece mobilde ayrı bir
ön-işleme yazmak gerekmez ve tutarsızlık riski kalmaz.

Çalıştırma:   python 02_train_model.py
"""
import numpy as np
import pandas as pd
import tensorflow as tf
from sklearn.metrics import classification_report, confusion_matrix
from sklearn.utils.class_weight import compute_class_weight

import config

AUTOTUNE = tf.data.AUTOTUNE


def load_csv(name):
    return pd.read_csv(config.PREPARED_DIR / f"{name}.csv")


def make_dataset(df, training):
    class_to_idx = {c: i for i, c in enumerate(config.CLASSES)}
    paths = df["path"].values
    labels = df["label"].map(class_to_idx).values.astype("int32")

    def load(path, label):
        img = tf.io.read_file(path)
        img = tf.io.decode_jpeg(img, channels=3)
        img = tf.image.resize(img, (config.IMG_SIZE, config.IMG_SIZE))
        return tf.cast(img, tf.float32), label          # 0-255 aralığında kalır

    ds = tf.data.Dataset.from_tensor_slices((paths, labels))
    if training:
        ds = ds.shuffle(len(df), seed=config.SEED)
    ds = ds.map(load, num_parallel_calls=AUTOTUNE)
    return ds.batch(config.BATCH_SIZE).prefetch(AUTOTUNE)


def build_model():
    # Veri artırma: telefon fotoğraflarındaki açı/ışık farkına dayanıklılık için
    augment = tf.keras.Sequential([
        tf.keras.layers.RandomFlip("horizontal"),
        tf.keras.layers.RandomRotation(0.08),
        tf.keras.layers.RandomZoom(0.15),
        tf.keras.layers.RandomBrightness(0.2, value_range=(0, 255)),
        tf.keras.layers.RandomContrast(0.2),
    ], name="augment")

    base = tf.keras.applications.MobileNetV2(
        input_shape=(config.IMG_SIZE, config.IMG_SIZE, 3), include_top=False, weights="imagenet")
    base.trainable = False

    inputs = tf.keras.Input(shape=(config.IMG_SIZE, config.IMG_SIZE, 3))
    x = augment(inputs)                                   # sadece eğitimde etkin
    x = tf.keras.layers.Rescaling(1.0 / 127.5, offset=-1)(x)   # 0-255 -> -1..1
    x = base(x, training=False)
    x = tf.keras.layers.GlobalAveragePooling2D()(x)
    x = tf.keras.layers.Dropout(0.3)(x)
    outputs = tf.keras.layers.Dense(len(config.CLASSES), activation="softmax")(x)
    return tf.keras.Model(inputs, outputs), base


def main():
    tf.keras.utils.set_random_seed(config.SEED)
    config.OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    train_df, val_df, test_df = load_csv("train"), load_csv("val"), load_csv("test")
    train_ds = make_dataset(train_df, True)
    val_ds = make_dataset(val_df, False)
    test_ds = make_dataset(test_df, False)

    # Sınıf ağırlığı: az örnekli sınıf hata yaptığında daha çok "ceza" alır
    y_train = train_df["label"].map({c: i for i, c in enumerate(config.CLASSES)}).values
    weights = compute_class_weight("balanced", classes=np.arange(len(config.CLASSES)), y=y_train)
    class_weight = {i: float(w) for i, w in enumerate(weights)}

    model, base = build_model()
    model.compile(optimizer=tf.keras.optimizers.Adam(config.LR_HEAD),
                  loss="sparse_categorical_crossentropy", metrics=["accuracy"])
    print("\n=== Aşama 1: yeni katman eğitiliyor ===")
    model.fit(train_ds, validation_data=val_ds, epochs=config.EPOCHS_HEAD, class_weight=class_weight)

    print("\n=== Aşama 2: ince ayar (son katmanlar) ===")
    base.trainable = True
    for layer in base.layers[:-config.FINE_TUNE_LAST_LAYERS]:
        layer.trainable = False
    model.compile(optimizer=tf.keras.optimizers.Adam(config.LR_FINE),
                  loss="sparse_categorical_crossentropy", metrics=["accuracy"])
    model.fit(train_ds, validation_data=val_ds, epochs=config.EPOCHS_FINE, class_weight=class_weight)

    # --- Test: model hiç görmediği veride nasıl? ---
    print("\n=== Test sonuçları ===")
    loss, acc = model.evaluate(test_ds, verbose=0)
    print(f"Test doğruluğu: {acc:.3f}")
    y_true = test_df["label"].map({c: i for i, c in enumerate(config.CLASSES)}).values
    y_pred = np.argmax(model.predict(test_ds, verbose=0), axis=1)
    print(classification_report(y_true, y_pred, target_names=config.CLASSES, digits=3))
    print("Karışıklık matrisi (satır=gerçek, sütun=tahmin):")
    print(confusion_matrix(y_true, y_pred))

    model.save(config.KERAS_MODEL_PATH)
    config.LABELS_PATH.write_text("\n".join(config.CLASSES) + "\n", encoding="utf-8")
    print(f"\nKaydedildi: {config.KERAS_MODEL_PATH}")


if __name__ == "__main__":
    main()
