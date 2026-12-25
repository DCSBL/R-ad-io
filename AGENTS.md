# AGENTS.md

General rules for how DCSBL works are in [DCSBL/ai](https://github.com/DCSBL/ai). Read `values.md`,
`working-with-ai.md` and the folder for your task there first. This file holds only what is about R(ad)io.

## Hard rules

- **No Spotify or Apple Music for now.** DCSBL took both out on 25 December 2026. Starting them by itself runs into the
  rules of Apple and Spotify; the code is in the history up to pull request 7.
- **Never record or store radio sound.** It is judged in memory and thrown away.
- **No station or Apple logos,** and no station name in the name of the app.
- **All UI text in `Localizable.xcstrings`,** in Dutch. Code holds keys only.
- **A new station only after `tools/check_stations.py`,** and only music stations.
- **Native look.** System lists, sheets and toolbars. Liquid Glass only on the player bar and buttons that float.

## Where things live

- The app is called R(ad)io. Where brackets are not allowed it is `R-ad-io`, such as the file
  of the app itself: the App Store refuses brackets there. The bundle ID stays `nl.dcsbl.rdio`.
- `Packages/RadioCore`: rules without UI or I/O, with tests. Thresholds are in `Limits.swift`.
- `R(ad)io/Mixer.swift`: the only writer of what is playing.
- `R(ad)io/Radio`, `Screens`: sound and detection, screens.

## Commits

`<component>(<type>): <short description>`. Components: `ios`, `core`, `ci`, `repo`.
