"""Asks every built-in station for a little sound and shows whether it sends the artist and title.

    python3 tools/check_stations.py

Reads the addresses from Station.swift, or from the command line when given. Fails when a station gives no sound.
"""

import re
import sys
import time
import urllib.error
import urllib.request

SOURCE = "Packages/RadioCore/Sources/RadioCore/Station.swift"
SECONDS = 25


def listen(url):
    request = urllib.request.Request(url, headers={"Icy-MetaData": "1", "User-Agent": "R-ad-io station check"})
    with urllib.request.urlopen(request, timeout=15) as stream:
        kind = stream.headers.get("Content-Type", "?")
        rate = stream.headers.get("icy-br", "?")
        interval = int(stream.headers.get("icy-metaint") or 0)
        if not interval:
            return kind, rate, len(stream.read(20_000)), ["no titles in this stream"]
        size, titles, end = 0, [], time.time() + SECONDS
        while time.time() < end:
            size += len(stream.read(interval))
            length = stream.read(1)
            if not length:
                break
            text = stream.read(length[0] * 16).rstrip(b"\0").decode("utf-8", "replace")
            if text and text not in titles:
                titles.append(text)
        return kind, rate, size, titles


def main():
    urls = sys.argv[1:] or re.findall(r'URL\(string: "(https://[^"]+)"', open(SOURCE).read())
    broken = 0
    for url in urls:
        try:
            try:
                kind, rate, size, titles = listen(url)
            except (TimeoutError, urllib.error.URLError) as error:
                print("again ", url, error, flush=True)
                time.sleep(10)
                kind, rate, size, titles = listen(url)
            good = size > 10_000 and "audio" in kind
            print("ok    " if good else "BROKEN", url, kind, rate, size, titles[:3], flush=True)
        except Exception as error:
            good = False
            print("BROKEN", url, type(error).__name__, error, flush=True)
        broken += not good
    sys.exit(1 if broken else 0)


if __name__ == "__main__":
    main()
