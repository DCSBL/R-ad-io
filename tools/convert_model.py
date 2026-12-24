"""Converts the speech and music network of inaSpeechSegmenter (MIT) to Core ML.

Also writes the reference values for the Swift tests. Run from the repo root on Linux or macOS:

    pip install tensorflow-cpu h5py coremltools
    pip download --no-deps inaSpeechSegmenter==0.6.8
    unzip inaSpeechSegmenter-0.6.8-py3-none-any.whl 'inaSpeechSegmenter/keras_speech_music_cnn.hdf5'
    python tools/convert_model.py inaSpeechSegmenter/keras_speech_music_cnn.hdf5
"""

import json
import sys

import coremltools as ct
import h5py
import keras
import numpy as np
import tensorflow as tf
from keras import layers

FRAMES, BANDS, SIZE, WINDOW, HOP, RATE = 68, 21, 512, 400, 160, 16000


def load(path):
    """Rebuilds the network by hand: the file is from Keras 2.3 and current Keras cannot open it."""
    file = h5py.File(path)
    config = json.loads(file.attrs["model_config"])["config"]
    weights = file["model_weights"]
    x = inputs = keras.Input((FRAMES, BANDS), name="features")
    loaded = []
    for item in config["layers"] if isinstance(config, dict) else config:
        kind, c = item["class_name"], item["config"]
        if kind == "Reshape":
            layer = layers.Reshape((FRAMES, BANDS, 1))
        elif kind == "Conv2D":
            layer = layers.Conv2D(c["filters"], tuple(c["kernel_size"]), padding=c["padding"])
        elif kind == "BatchNormalization":
            layer = layers.BatchNormalization(epsilon=c["epsilon"])
        elif kind == "Activation":
            layer = layers.Activation(c["activation"])
        elif kind == "MaxPooling2D":
            layer = layers.MaxPooling2D(tuple(c["pool_size"]), tuple(c["strides"]), padding=c["padding"])
        elif kind == "Flatten":
            layer = layers.Flatten()
        elif kind == "Dense":
            layer = layers.Dense(c["units"], activation=c["activation"])
        elif kind == "Dropout":
            continue
        else:
            raise ValueError(f"unknown layer {kind}")
        x = layer(x)
        names = weights[c["name"]].attrs["weight_names"] if c["name"] in weights else []
        if len(names):
            loaded.append((layer, [weights[c["name"]][name][()] for name in names]))
    for layer, values in loaded:
        layer.set_weights(values)
    return keras.Model(inputs, x)


def features(samples):
    """Log mel patches, the reference for LogMelStream.swift."""
    mel = lambda f: 2595 * np.log10(1 + f / 700)
    hertz = lambda m: 700 * (10 ** (m / 2595) - 1)
    edges = hertz(np.linspace(mel(100.0), mel(8000.0), 26))
    freq = np.arange(SIZE // 2 + 1) * RATE / SIZE
    bank = np.zeros((BANDS, len(freq)))
    for band in range(BANDS):
        a, b, c = edges[band : band + 3]
        up, down = (freq > a) & (freq <= b), (freq > b) & (freq < c)
        bank[band][up] = 2 / (c - a) * (freq[up] - a) / (b - a)
        bank[band][down] = 2 / (c - a) * (c - freq[down]) / (c - b)
    count = (len(samples) - WINDOW) // HOP + 1
    frames = np.stack([samples[i * HOP : i * HOP + WINDOW] for i in range(count)])
    frames = frames - 0.97 * np.concatenate([frames[:, :1], frames[:, :-1]], 1)
    power = np.abs(np.fft.rfft(frames * np.hanning(WINDOW), SIZE)) ** 2
    logmel = np.log(np.maximum(power @ bank.T, 1e-30))
    patches = np.stack([logmel[i : i + FRAMES] for i in range(0, count - FRAMES + 1, FRAMES // 2)])
    return (patches - patches.mean((1, 2), keepdims=True)) / patches.std((1, 2), keepdims=True)


def test_signal():
    """The same signal as LogMelStreamTests.swift."""
    t = np.arange(32000) / RATE
    glide = np.sin(2 * np.pi * (300 * t + 400 * t * t)) * (0.6 + 0.4 * np.sin(2 * np.pi * 4 * t))
    return 0.3 * glide + 0.05 * np.sin(2 * np.pi * 120 * t)


def talk_like_patch():
    """A patch the network calls talk: noise in syllables. Without it a dead model could still pass the test."""
    rng = np.random.default_rng(3)
    t = np.arange(RATE) / RATE
    noise = np.convolve(rng.normal(size=RATE), np.ones(6) / 6, "same")
    voice = sum(np.sin(2 * np.pi * 130 * k * t + 3 * np.sin(2 * np.pi * 3 * t)) / k for k in range(1, 25))
    syllables = np.clip(np.sin(2 * np.pi * 4.5 * t), 0.003, 1)
    return features((voice + noise * (np.sin(2 * np.pi * 4.5 * t) < 0)) * syllables + 0.0005 * noise)[0]


def main():
    model = load(sys.argv[1])
    call = tf.function(lambda features: tf.identity(model(features, training=False), name="probabilities"))
    concrete = call.get_concrete_function(tf.TensorSpec((1, FRAMES, BANDS), tf.float32, name="features"))
    converted = ct.convert(
        [concrete],
        source="tensorflow",
        convert_to="mlprogram",
        compute_precision=ct.precision.FLOAT16,
        minimum_deployment_target=ct.target.iOS17,
        inputs=[ct.TensorType(name="features", shape=(1, FRAMES, BANDS), dtype=np.float32)],
        outputs=[ct.TensorType(dtype=np.float32)],
    )
    output = converted.get_spec().description.output[0].name
    if output != "probabilities":
        spec = converted.get_spec()
        ct.utils.rename_feature(spec, output, "probabilities")
        converted = ct.models.MLModel(spec, weights_dir=converted.weights_dir)
    converted.short_description = "Speech or music in 0.7 seconds of audio"
    converted.author = "INA (David Doukhan), inaSpeechSegmenter"
    converted.license = "MIT"
    converted.save("RadioMixup/Resources/SpeechMusic.mlpackage")

    patches = features(test_signal())
    talk = talk_like_patch()
    score = lambda patch: float(model.predict(patch[None].astype("float32"), verbose=0)[0, 0])
    rounded = lambda patch: [round(float(value), 5) for value in patch.ravel()]
    reference = {
        "first": rounded(patches[0]),
        "firstScore": score(patches[0]),
        "talk": rounded(talk),
        "talkScore": score(talk),
        "patches": len(patches),
    }
    with open("Packages/RadioCore/Tests/RadioCoreTests/Fixtures/features.json", "w") as file:
        json.dump(reference, file)
    print({key: reference[key] for key in ("firstScore", "talkScore", "patches")})


if __name__ == "__main__":
    main()
