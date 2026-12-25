# AGENTS.md

General rules for how DCSBL works are in [DCSBL/ai](https://github.com/DCSBL/ai). Read `values.md`,
`working-with-ai.md` and the folder for your task there first. This file holds only what is about Rdio.

## Hard rules

- **A person starts Apple Music.** App Store guideline 4.5.2. Starting it without a tap exists only as an experiment
  behind the switch in the Detectie screen, off by default. Remove it before a build goes to external testers.
- **Spotify only as an experiment for yourself.** Its developer policy (III.5) forbids mixing it with other streams, and
  a Client ID of your own does not change that. It is behind a switch in the Detectie screen, off by default. Remove
  it before a build goes to anyone else: `Spotify*.swift`, `usesSpotify` and the `spotify` texts.
- **Never record or store radio sound.** It is judged in memory and thrown away.
- **No station or Apple logos,** and no station name in the name of the app.
- **All UI text in `Localizable.xcstrings`,** in Dutch. Code holds keys only.
- **A new station only after `tools/check_stations.py`,** and only music stations.
- **Native look.** System lists, sheets and toolbars. Liquid Glass only on the player bar and buttons that float.

## Where things live

- `Packages/RadioCore`: rules without UI or I/O, with tests. Thresholds are in `Limits.swift`.
- `Rdio/Mixer.swift`: the only writer of what is playing.
- `Rdio/Radio`, `Music`, `Screens`: sound and detection, Apple Music and notifications, screens.

## Commits

`<component>(<type>): <short description>`. Components: `ios`, `core`, `ci`, `repo`.
