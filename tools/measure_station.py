"""Listens to a station and puts the talk score of the network next to the titles in the stream.

Shows whether the titles are on time and complete enough to use for the detection. Keeps no sound: every piece is
judged and thrown away.

    python3 tools/measure_station.py <network.hdf5> <stream address> <minutes>
"""

import collections
import json
import subprocess
import sys
import threading
import time
import urllib.request

import numpy as np

from convert_model import RATE, features, load

STEP = 5440  # 0.34 seconds, one score


def main():
    model = load(sys.argv[1])
    url, minutes = sys.argv[2], float(sys.argv[3])
    titles, scores = [], []
    end = time.time() + minutes * 60
    decoder = subprocess.Popen(
        ["ffmpeg", "-loglevel", "error", "-f", "mp3", "-i", "pipe:0"]
        + ["-ac", "1", "-ar", str(RATE), "-f", "f32le", "pipe:1"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
    )

    def receive():
        position = 0
        while time.time() < end:
            try:
                request = urllib.request.Request(url, headers={"Icy-MetaData": "1", "User-Agent": "R-ad-io measurement"})
                with urllib.request.urlopen(request, timeout=20) as stream:
                    interval, rate = int(stream.headers["icy-metaint"]), int(stream.headers["icy-br"].split(",")[0])
                    while time.time() < end:
                        sound = stream.read(interval)
                        size = stream.read(1)
                        if not size:
                            break
                        decoder.stdin.write(sound)
                        position += len(sound)
                        text = stream.read(size[0] * 16).rstrip(b"\0").decode("utf-8", "replace")
                        seconds = position * 8 / (rate * 1000)
                        if text and (not titles or titles[-1][1] != text):
                            titles.append((round(seconds, 1), text))
                            print(f"TITLE {clock()} {seconds:8.1f} {text}", flush=True)
            except Exception as error:
                print("LOST", clock(), error, flush=True)
                time.sleep(3)
        decoder.stdin.close()

    threading.Thread(target=receive, daemon=True).start()
    recent = collections.deque(maxlen=24)
    kept, state, count = np.zeros(0, "float32"), "unknown", 0
    while data := decoder.stdout.read(STEP * 4 * 30):
        kept = np.concatenate([kept, np.frombuffer(data[: len(data) // 4 * 4], "float32")])
        if len(kept) < 11120 + STEP:
            continue
        patches = np.nan_to_num(features(kept.astype("float64")))
        kept = kept[len(patches) * STEP :]
        for score in model.predict(patches.astype("float32"), verbose=0)[:, 0]:
            count += 1
            scores.append(round(float(score), 2))
            recent.append(float(score))
            average, before = sum(recent) / len(recent), state
            if len(recent) == 24 and (average > 0.4 or average < 0.2):
                state = "talk" if average > 0.4 else "music"
            if state != before:
                print(f"SOUND {clock()} {count * 0.34:8.1f} {state}", flush=True)
    print("DATA", json.dumps({"titles": titles, "scores": scores}, separators=(",", ":")))


def clock():
    return time.strftime("%H:%M:%S", time.gmtime())


if __name__ == "__main__":
    main()
