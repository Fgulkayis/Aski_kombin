"""3. adım: Eğitilmiş Keras modelini telefon için TFLite'a çevir ve kontrol et.

  - Optimize.DEFAULT: model boyutunu küçültür
  - Sağlama testi: Keras ile TFLite aynı resme aynı sınıfı veriyor mu?
  - Dosyaları mobile/assets/model/ klasörüne kopyalar (uygulama oradan okur)

Çalıştırma:   python 03_convert_tflite.py
"""
import shutil

import numpy as np
import pandas as pd
import tensorflow as tf

import config


def convert():
    model = tf.keras.models.load_model(config.KERAS_MODEL_PATH)
    converter = tf.lite.TFLiteConverter.from_keras_model(model)
    converter.optimizations = [tf.lite.Optimize.DEFAULT]
    tflite_bytes = converter.convert()
    config.TFLITE_MODEL_PATH.write_bytes(tflite_bytes)
    print(f"TFLite boyutu: {len(tflite_bytes) / 1e6:.1f} MB -> {config.TFLITE_MODEL_PATH}")
    return model


def load_image(path):
    img = tf.io.decode_jpeg(tf.io.read_file(path), channels=3)
    img = tf.image.resize(img, (config.IMG_SIZE, config.IMG_SIZE))
    return tf.cast(img, tf.float32).numpy()[None, ...]


def sanity_check(model, n=30):
    """Keras ve TFLite aynı tahmini veriyor mu?"""
    test = pd.read_csv(config.PREPARED_DIR / "test.csv").sample(n, random_state=config.SEED)
    interp = tf.lite.Interpreter(model_path=str(config.TFLITE_MODEL_PATH))
    interp.allocate_tensors()
    inp, out = interp.get_input_details()[0], interp.get_output_details()[0]
    same = 0
    for path in test["path"]:
        x = load_image(path)
        k = int(np.argmax(model.predict(x, verbose=0)))
        interp.set_tensor(inp["index"], x)
        interp.invoke()
        t = int(np.argmax(interp.get_tensor(out["index"])))
        same += int(k == t)
    print(f"Keras ile TFLite aynı tahmini verdi: {same}/{n}")
    if same < n * 0.9:
        print("UYARI: Uyum düşük, dönüşümde bir sorun olabilir!")


def copy_to_app():
    config.MOBILE_MODEL_DIR.mkdir(parents=True, exist_ok=True)
    shutil.copy(config.TFLITE_MODEL_PATH, config.MOBILE_MODEL_DIR / "model.tflite")
    shutil.copy(config.LABELS_PATH, config.MOBILE_MODEL_DIR / "labels.txt")
    print(f"Uygulamaya kopyalandı: {config.MOBILE_MODEL_DIR}")


if __name__ == "__main__":
    m = convert()
    sanity_check(m)
    copy_to_app()
