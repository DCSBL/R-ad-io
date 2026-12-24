# To TestFlight

You need a paid Apple Developer account. Internal testers are people in your own App Store Connect team.

## Once

1. **App ID.** On [developer.apple.com/account/resources/identifiers](https://developer.apple.com/account/resources/identifiers/list)
   add an App ID with bundle ID `nl.dcsbl.radiomixup`. On the App Services tab, switch on **MusicKit**. Without it
   there is no Apple Music.
2. **App.** In [App Store Connect](https://appstoreconnect.apple.com/apps) add an iOS app with that bundle ID, name
   `Radio-mixup`, language Dutch, SKU `radiomixup`.
3. **Testers.** In that app, under TestFlight, make an internal group and add yourself.

## A build from Xcode

1. Open `RadioMixup.xcodeproj`, select the target, choose your team under Signing & Capabilities.
2. Choose Any iOS Device, then Product > Archive, then Distribute App > TestFlight Internal Only.

## A build from GitHub

1. In App Store Connect under Users and Access > Integrations, make a team key with the role Admin.
2. In the repo under Settings > Secrets and variables > Actions, add `APP_STORE_CONNECT_KEY_ID`,
   `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_KEY` (the whole text of the .p8 file) and `APPLE_TEAM_ID`.
3. Under Actions, run **TestFlight**.

## First test on the phone

MusicKit and the lock screen only work on a real iPhone.

1. Choose NPO Radio 2, press play, choose a playlist.
2. Lock the phone for 15 minutes, with some talk in it.
3. Open Detectie. Every minute should have about 175 scores, also in the lines with `[background]`.
4. When the notification comes, start the playlist from the lock screen. Check that the radio returns by itself.
5. Share the log and use it to set `Limits.swift`.
