# Architecture

## From sound to volume

1. `RadioPlayer` plays the stream and hands every piece of sound to `TalkClassifier`.
2. `TalkClassifier` makes it 16 kHz mono. `LogMelStream` turns that into patches of 0.7 seconds, and a small network
   gives each patch a chance of talk, on the phone.
3. `TalkMeter` averages 8 seconds into music or talk. `ContentJudge` puts the titles in front of it.
4. `SwitchRules` waits for "Na", looks which kind of talk it is, and says whether the radio should be quiet. After 3
   seconds of music it is back.
5. `Mixer` follows it.

Silent is 66 dB down instead of off. The network looks at the shape of the sound and not the volume, so it still knows
when the music is back.

## Ads and news, or a presenter

Neither the titles nor the network can tell these apart, so `SwitchRules` goes by the clock. Talk between 54 minutes
past and 7 past the hour, or longer than 90 seconds, counts as ads and news. The rest is a presenter.

This comes from 320 minutes of NPO Radio 2: five blocks, all from 55 or 56 minutes past and ten to eleven minutes long,
and other talk of at most 75 seconds. Two limits follow from it. A presenter who talks around the hour counts as ads
and news, and ads at another time are only known after 90 seconds. Commercial stations have ads at other times, so
there it works less well.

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

NPO stations are judged by their titles first, with the network as backup, because they name the programme during
talk, news and ads. On other stations the title of the last song stays, so there the network decides alone.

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
