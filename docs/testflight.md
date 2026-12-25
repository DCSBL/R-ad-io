# To TestFlight

You need a paid Apple Developer account. Internal testers are people in your own App Store Connect team.

## Once

1. **App ID.** On [developer.apple.com/account/resources/identifiers](https://developer.apple.com/account/resources/identifiers/list)
   add an App ID with bundle ID `nl.dcsbl.rdio`. It needs no extra services.
2. **App.** In [App Store Connect](https://appstoreconnect.apple.com/apps) add an iOS app with that bundle ID, name
   `R(ad)io`, language Dutch, SKU `rdio`.
3. **Testers.** In that app, under TestFlight, make an internal group and add yourself.

## A build from Xcode

1. Open `R(ad)io.xcodeproj`, select the target, choose your team under Signing & Capabilities.
2. Choose Any iOS Device, then Product > Archive, then Distribute App > TestFlight Internal Only.

## A build from GitHub

1. In App Store Connect under Users and Access > Integrations, make a team key with the role Admin.
2. In the repo under Settings > Secrets and variables > Actions, add `APP_STORE_CONNECT_KEY_ID`,
   `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_KEY` (the whole text of the .p8 file) and `APPLE_TEAM_ID`.
3. Under Actions, run **TestFlight**.

## First test on the phone

The lock screen and AirPlay only work on a real iPhone.

1. Choose NPO Radio 2 and press play.
2. Lock the phone for 15 minutes, with some talk in it. Check that the radio goes down and comes back.
3. Open Instellingen > Debug. Every minute should have about 175 scores, also in the lines with `[background]`.
4. Send the radio to an AirPlay speaker and back. It should go on after a short gap.
5. Share the log and use it to set `Limits.swift`.
