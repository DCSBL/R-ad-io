# Radio-mixup

An iPhone app that plays live radio, hears when the music stops for talk or ads, and offers an Apple Music playlist
until the music is back. Native Swift, iOS 26 and up.

- [docs/testflight.md](docs/testflight.md): from this repo to a build on your iPhone
- [docs/architecture.md](docs/architecture.md): how it works, network connections, standard parts, known limits
- [AGENTS.md](AGENTS.md): rules for working in this repo

Open `RadioMixup.xcodeproj` in Xcode 26 or later. Run the rules without a phone:

    swift test --package-path Packages/RadioCore

Run the UI tests in Xcode with Cmd+U. Checks runs both on every pull request and keeps the screenshots of every screen
with the run.
