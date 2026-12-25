# Architecture

## From sound to volume

1. `RadioPlayer` plays the stream and hands every piece of sound to `TalkClassifier`.
2. `TalkClassifier` makes it 16 kHz mono. `LogMelStream` turns that into patches of 0.7 seconds, and a small network
   gives each patch a chance of talk, on the phone.
3. `TalkMeter` averages 8 seconds into music or talk. `ContentJudge` puts the titles in front of it.
4. `SwitchRules` waits for "Na" and says the radio should be quiet. After 3 seconds of music it is back.
5. `Mixer` follows it.

Silent is 66 dB down instead of off. The network looks at the shape of the sound and not the volume, so it still knows
when the music is back.

## Why there is no choice between ads and a presenter

It was there for a day, by the clock. On 25 December 2026 we measured 14 stations for 130 minutes each, with speech
recognition counting words such as "korting" and "journaal" to know what was really said: 68 pieces of ads and news,
150 of something else. Every way to tell them apart was tested on stations it had not seen.

| Way | Ads and news right | The rest right |
|---|---|---|
| The clock and longer than 90 seconds | 93% | 81% |
| A model on the values inside our network, 60 seconds of sound | 85% | 64% |
| A model on loudness and changes, 60 seconds of sound | 70% | 72% |
| The title of the station | only on Joe, Radio 538, Sky Radio and KINK | |

DCSBL wants something reliable or nothing. So the radio goes quiet whenever there is no music. It was Christmas Day; a
normal working day may have more ads.

## AirPlay

The button is `AVRoutePickerView` of iOS. The audio session is long-form audio, so the radio has its own speaker, apart
from other apps. iOS stops the audio engine when the speaker changes and AudioStreaming does not start it again, so
`RadioPlayer` connects again. That gives a short gap.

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

No real radio, no Dutch and hardly any singing in that test. Expect to change `Limits.swift` after listening to real stations.

## Song titles

Most stations send artist and title in the stream. `Track` reads them. Qmusic and Joe send the title first, NPO sends
the programme between songs. `tools/check_stations.py` shows what every station sends.

A title can also say there is no music, and then it goes before the network:

| Station | During ads and news |
|---|---|
| NPO | its own name and the programme, also when a presenter talks |
| Joe | `Ad break` and `JOE nieuws` |
| Radio 538, Sky Radio, KINK | an empty title |
| The others | the last song stays, so only the network counts |

This is how often the radio came back too early in a block of ads and news, in 130 minutes:

| Station | Network alone | With the titles |
|---|---|---|
| Radio 538 | 14 | 4 |
| Sky Radio | 8 | 0 |
| Joe | 9 | 5 |
| KINK | 5 | 3 |

100% NL, Radio 10 and SLAM! have no such title and came back too early 10 or 11 times.

Measured on 320 minutes of the Top 2000 with `tools/measure_station.py`, with "Na" at 10 seconds. What is talk comes
from the scores of the network, nobody listened along:

| | Titles and network | Network alone |
|---|---|---|
| Times the radio went quiet | 36 | 50 |
| Of those, mostly during music | 8 | 11 |
| Blocks around the hour in one stretch | 4 of 5 | 0 of 5 |

Titles come 5 to 10 seconds late, so the first seconds of a break and of the next song are missed. Only Radio 2 was
measured, and by a computer: the app on a phone has its own delay.

## Network connections

| To | When | What for |
|---|---|---|
| The chosen station, see `Station.swift` | while the radio plays | the stream |

Nothing else. No analytics, no server of our own. 192 kbps is about 84 MB an hour.

## Standard parts

| Part | Licence | Why |
|---|---|---|
| [AudioStreaming](https://github.com/dimitris-c/AudioStreaming) | MIT | plays Icecast, reads titles and gives us the sound, which AVPlayer does not reliably do for live streams |
| [inaSpeechSegmenter](https://github.com/ina-foss/inaSpeechSegmenter) 0.6.8, speech and music network | MIT | trained on broadcast sound; converted with `tools/convert_model.py` |
| AVKit, Core ML, Accelerate | Apple | |

## Known limits

- A connection that drops while the phone is locked may not come back: without sound iOS can pause the app before the
  retry after 3 seconds.
- The station addresses come from public lists, not from the stations.
- Qmusic is not in the list: its stream answered GitHub once and then no more. Add it by hand with
  `https://stream.qmusic.nl/qmusic/mp3`; the app knows that it sends the title first.
- The app needs permission from the stations before it goes to anyone outside the team.
