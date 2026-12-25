"""Measures what tells ads, news and presenters apart: everything the stream says next to the sound, the output of the
network, and signal words in the speech. Temporary, not for main.

Keeps no sound and prints no sentences: speech becomes counts of the words in WORDS, and is thrown away.

    python3 tools/measure_kinds.py <network.hdf5> <stream address> <minutes>
"""

import base64
import json
import queue
import re
import subprocess
import sys
import threading
import time
import urllib.request

import keras
import numpy as np
from faster_whisper import WhisperModel

from convert_model import RATE, features, load

STEP = 5440
CHUNK = 30 * RATE
WORDS = {
    "ads": r"korting|aanbieding|bestel|\beuro\b|€|procent|%|punt ?nl|\.nl|punt ?com|\.com|\bactie|gratis|voordeel|\bprijs|"
    r"winkel|\bkoop|\bsale\b|shop|\bnu bij\b|alleen deze week|voorwaarden|vraag je|\bapp\b|probeer|abonnement|"
    r"verzeker|hypothe|energie|lenen kost|speel bewust|18 ?plus|18\+|supermarkt|profiteer|bespaar|bezoek|ontdek|"
    r"kijk op|ga naar|vakantie|boek ",
    "news": r"nieuws|journaal|\bnos\b|\banp\b|minister|president|kabinet|kamer|politie|\bbrand|slachtoffer|gewond|overleden|"
    r"verdacht|rechtbank|oekra|rusland|trump|isra|gaza|gemeente|onderzoek|volgens|regering|verkiezing|"
    r"paus|aanval|oorlog|minister-president|woordvoerder",
    "weather": r"\bweer\b|graden|bewolk|\bzon\b|zonnig|regen|\bwind|vorst|temperatu|opklaring|vannacht|sneeuw|\bbuien",
    "traffic": r"\bfile|kilometer|knooppunt|\ba ?\d{1,2}\b|verkeer|vertraging|flits|rijstro|afrit",
    "presenter": r"luister|liedje|\bplaat|nummer|\bband\b|zanger|top 2000|\bstem|muziek|\blied|studio|goedemorgen|goedemiddag|"
    r"goedenavond|welkom|bericht|appje|\bdj\b|uitzending|jullie|hallo|kerst|request|album|concert",
}


def main():
    model = load(sys.argv[1])
    before = [layer for layer in model.layers if layer.__class__.__name__ == "Dense"][-1].input
    both = keras.Model(model.inputs, [model.outputs[0], before])
    print("SIZE", before.shape, flush=True)
    whisper = WhisperModel("small", device="cpu", compute_type="int8", cpu_threads=3)
    url, end = sys.argv[2], time.time() + float(sys.argv[3]) * 60
    decoder = subprocess.Popen(
        ["ffmpeg", "-loglevel", "error", "-f", "mp3", "-i", "pipe:0", "-ac", "1", "-ar", str(RATE), "-f", "f32le", "pipe:1"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
    )

    def receive():
        position, last = 0, None
        while time.time() < end:
            try:
                request = urllib.request.Request(url, headers={"Icy-MetaData": "1", "User-Agent": "Rdio measurement"})
                with urllib.request.urlopen(request, timeout=20) as stream:
                    print("HEADERS", dict(stream.headers), flush=True)
                    interval, rate = int(stream.headers["icy-metaint"]), int(stream.headers["icy-br"].split(",")[0])
                    while time.time() < end:
                        sound = stream.read(interval)
                        size = stream.read(1)
                        if not size:
                            break
                        decoder.stdin.write(sound)
                        position += len(sound)
                        text = stream.read(size[0] * 16).rstrip(b"\0").decode("utf-8", "replace")
                        if text and text != last:
                            last = text
                            print(f"META {clock()} {position * 8 / (rate * 1000):.1f} {json.dumps(text)}", flush=True)
            except Exception as error:
                print("LOST", clock(), type(error).__name__, error, flush=True)
                time.sleep(3)
        decoder.stdin.close()

    waiting = queue.Queue(maxsize=40)

    def understand():
        while (item := waiting.get()) is not None:
            start, sound = item
            segments, _ = whisper.transcribe(
                sound, language="nl", beam_size=1, condition_on_previous_text=False, vad_filter=False
            )
            found = []
            for part in segments:
                text = part.text.lower()
                hits = {kind: re.findall(words, text) for kind, words in WORDS.items()}
                hits = {kind: sorted(set(word.strip() for word in words)) for kind, words in hits.items() if words}
                found.append([round(start + part.start, 1), round(start + part.end, 1), len(text.split()), hits])
            print("WORDS", json.dumps(found, ensure_ascii=False, separators=(",", ":")), flush=True)

    threading.Thread(target=receive, daemon=True).start()
    worker = threading.Thread(target=understand)
    worker.start()
    kept, chunk, start = np.zeros(0, "float32"), np.zeros(0, "float32"), 0.0
    while data := decoder.stdout.read(CHUNK * 4):
        chunk = np.frombuffer(data[: len(data) // 4 * 4], "float32").copy()
        kept = np.concatenate([kept, chunk])
        if len(kept) < 11120 + STEP:
            continue
        patches = np.nan_to_num(features(kept.astype("float64"))).astype("float32")
        kept = kept[len(patches) * STEP :]
        scores, inner = both.predict(patches, verbose=0)
        # Loudness is what an ad changes first, so it is kept as one number per second.
        seconds = chunk[: len(chunk) // RATE * RATE].reshape(-1, RATE)
        loud = np.round(10 * np.log10((seconds**2).mean(1) + 1e-9), 1).tolist()
        print("SCORES", round(start, 1), json.dumps([round(float(value), 2) for value in scores[:, 0]]), loud, flush=True)
        for index, part in enumerate(np.array_split(inner, 3)):
            both_kinds = np.concatenate([part.mean(0), part.std(0)]).astype("float16")
            print("INNER", round(start + index * 10, 1), base64.b64encode(both_kinds.tobytes()).decode(), flush=True)
        if (scores[:, 0] > 0.5).mean() > 0.25:
            try:
                waiting.put_nowait((start, chunk))
            except queue.Full:
                print("BUSY", start, flush=True)
        start += len(chunk) / RATE
    waiting.put(None)
    worker.join()


def clock():
    return time.strftime("%H:%M:%S", time.gmtime())


if __name__ == "__main__":
    main()
