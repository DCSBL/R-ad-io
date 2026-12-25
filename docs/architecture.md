# Architecture

## From radio to playlist

1. `RadioPlayer` plays the stream and hands every piece of sound to `TalkClassifier`.
2. `TalkClassifier` makes it 16 kHz mono. `LogMelStream` turns that into patches of 0.7 seconds, and a small network
   gives each patch a chance of talk, on the phone.
3. `TalkMeter` averages 8 seconds into music or talk. `ContentJudge` puts the titles in front of it. `SwitchRules` waits for "Na" and then gives one advice.
4. `Mixer` follows it: turn the radio down, turn it silent, or a notification for the playlist. Back to normal after 3
   seconds of music, or 12 when a playlist plays.

While the playlist plays, the radio goes on at 66 dB down instead of muted. The network looks at the shape of the
sound and not the volume, so it still knows when the music is back.

## Why not Apple's SoundAnalysis

Developers report that it stops when the phone locks, because it wants the graphics chip
([1](https://developer.apple.com/forums/thread/765376), [2](https://developer.apple.com/forums/thread/811582)).
Our network runs on the CPU only.

## How good is the detection

Measured with the original network on 23 speech clips and 28 pieces of game music, average over 8 seconds:

| Sound | Called talk (above 0.4) |
|---|---|
| Plain speech | 100% |
| Speech over music, 15 dB louder | 76% |
| Speech over music, 5 dB louder | 45% |
| Music | 7% |

No real radio, no Dutch and hardly any singing in that test. The network cannot tell an ad from a presenter; only
the length of the talk separates them. Expect to change `Limits.swift` after listening to real stations.

## Spotify

An experiment for personal use, see the hard rule in `AGENTS.md`. You sign in with a developer app of your own, with
PKCE and without a client secret. The refresh token is in the keychain and lasts 180 days. The app then tells the
Spotify app on the phone what to play through the Web API, never a speaker elsewhere.

- Spotify has to be awake. When its app has been closed or quiet for a while, the phone is not in the list of devices
  and the Web API cannot reach it. Nothing keeps it awake: its connection ends about 30 seconds after a pause.
  So the app opens Spotify at the playlist and presses play as soon as it answers. iOS allows that only from an open
  app, so the button in the notification opens Rdio first and a locked phone has to be unlocked.
- Needs Premium. A developer app allows five accounts, added under User Management.

## Song titles

Most stations send artist and title in the stream. `Track` reads them. Qmusic and Joe send the title first, NPO sends
the programme between songs. `tools/check_stations.py` shows what every station sends.

NPO stations are judged by their titles first, with the network as backup, because they name the programme during
talk, news and ads. On other stations the title of the last song stays, so there the network decides alone.

Measured on 70 minutes of the Top 2000 with `tools/measure_station.py`, with "Na" at 10 seconds:

| | Titles and network | Network alone |
|---|---|---|
| Times the radio went quiet | 6, all real breaks | 11 |
| Eleven minutes of ads and news | one stretch | broken up by a jingle |

Titles come 5 to 10 seconds late, so the first seconds of a break and of the next song are missed. Only Radio 2 was
measured, and by a computer: the app on a phone has its own delay.

## Network connections

| To | When | What for |
|---|---|---|
| The chosen station, see `Station.swift` | while radio or playlist plays | the stream |
| Apple Music, through MusicKit | choosing and playing a playlist | your library and the music |
| `accounts.spotify.com`, `api.spotify.com` | only with the Spotify experiment on | sign-in, your playlists, play and pause |

Nothing else. No analytics, no server of our own. 192 kbps is about 84 MB an hour.

## Standard parts

| Part | Licence | Why |
|---|---|---|
| [AudioStreaming](https://github.com/dimitris-c/AudioStreaming) | MIT | plays Icecast, reads titles and gives us the sound, which AVPlayer does not reliably do for live streams |
| [inaSpeechSegmenter](https://github.com/ina-foss/inaSpeechSegmenter) 0.6.8, speech and music network | MIT | trained on broadcast sound; converted with `tools/convert_model.py` |
| MusicKit, Core ML, Accelerate | Apple | |

## Known limits

- A connection that drops while the phone is locked may not come back: without sound iOS can pause the app before the
  retry after 3 seconds.
- The station addresses come from public lists, not from the stations.
- Qmusic is not in the list: its stream answered GitHub once and then no more. Add it by hand with
  `https://stream.qmusic.nl/qmusic/mp3`; the app knows that it sends the title first.
- The app needs permission from the stations before it goes to anyone outside the team.
