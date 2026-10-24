# 小咪 / 窝知（AIdol S2）

Native iOS app for the AIdol S2 nest scale and companion. It is a SwiftUI port of the web app on `feat/app-bluetooth-integration` at commit `30f08f9`. The phone app talks to the same companion and avatar APIs, and it reads the nest scale over BLE once the hardware module is a BLE UART (not classic Bluetooth).

Requires **Xcode 16 or newer** and **iOS 16** or newer. This repository was prepared on a machine without macOS, so the app target itself has not been compiled here. The scale parser, locking rules, and kitten-history JSON are covered by the Swift package tests under `Packages/AIdolCore`.

## Open the project

1. Install Xcode 16 or newer from the Mac App Store, and open it once so it finishes installing the iOS platform.
2. Double-click `AIdolS2.xcodeproj` (or choose File → Open and select that file).
3. Wait until the package `AIdolCore` finishes resolving. If Xcode asks to trust the project, trust it.

The first launch is already signed in as the demo household 小林 / 秋秋. The scale starts in 实物蓝牙 and shows as disconnected, same as the web app. One tap switches to 演示模式 if you do not have hardware. Layout notes are in `FIDELITY.md`.

## Signing and bundle id

1. In the project navigator, select the **AIdolS2** project, then the **AIdolS2** app target.
2. Open **Signing & Capabilities**.
3. Leave **Automatically manage signing** on.
4. Choose your Apple Developer **Team**. The project does not pin a team.
5. The placeholder bundle id is `com.aidol.s2`. Change **Bundle Identifier** to an id your team owns (for example `com.yourcompany.aidol.s2`) before you upload. Also change the **AIdolS2Tests** target from `com.aidol.s2.tests` to `<your id>.tests` if you change the app id.
6. The display name is **小咪**.

## Run

1. Choose an iPhone simulator, or a phone you have registered.
2. Product → Run (⌘R).
3. Product → Test (⌘U) runs the same parser and locking tests as the Swift package. They live in `Packages/AIdolCore/Tests` and are compiled into the **AIdolS2Tests** target.

我的 → 猫窝体重秤 starts on **实物蓝牙** (disconnected). Switch to **演示模式** to see a measurement without hardware. Default service / characteristic are **FFE0 / FFE1**. The app only subscribes to notifications. It never writes to the scale. Page text uses bundled Outfit with PingFang SC for Chinese. The system bars stay SF Pro, and the app forces light mode.

## Archive and upload to TestFlight

1. In the scheme toolbar, set the run destination to **Any iOS Device (arm64)**. Archive is disabled for a simulator.
2. Confirm the **AIdolS2** scheme is selected (Product → Scheme → AIdolS2).
3. Product → Archive. The shared scheme archives the Release configuration.
4. When the Organizer opens, select the archive and click **Distribute App**.
5. Choose **App Store Connect** → **Upload**.
6. Leave the defaults (automatic signing, upload symbols). Xcode re-signs with the team you selected.
7. In [App Store Connect](https://appstoreconnect.apple.com), open the app record for this bundle id (create the record first if it does not exist: New App, iOS, the same bundle id, name 小咪 or whatever you want on the store).
8. Open the **TestFlight** tab. After processing finishes, add yourself or testers to an internal group.
9. Export compliance is already answered in `Info.plist`: `ITSAppUsesNonExemptEncryption` is false, so the usual encryption question should not block the build. The app uses only standard HTTPS.

Bluetooth permission is requested the first time you scan (`NSBluetoothAlwaysUsageDescription`). Camera and photo library strings are included for the cat-photo step.

## Backend

The default API root is `https://aidol-s2-api.vercel.app`, the same host the web app rewrites `/api` to. Change it under 我的 → API 根地址 if you are running the `server/` folder yourself. Local network HTTP is allowed (`NSAllowsLocalNetworking`). There is no API key in the web client, and there is none here.

## Without Xcode

On a machine with the Swift toolchain:

```bash
cd Packages/AIdolCore
swift test
```

That builds and runs the parser, GBK framing, stability lock, weigh-session sequence, and the bundled kitten history file. It does not compile SwiftUI or CoreBluetooth.

## Layout

| Path | What it is |
| --- | --- |
| `AIdolS2.xcodeproj` | App and unit-test targets, automatic signing, iOS 16 |
| `AIdolS2/` | SwiftUI screens, `AppModel`, `APIClient`, `BluetoothScaleService` |
| `Packages/AIdolCore/` | Protocol, locking, demo scale bytes, health math |
| `PORTING.md` | Web feature → iOS type map, including what is not ported |

The original web tree (including large video) is not committed. Images and clips the app shows are in `AIdolS2/Resources` and the asset catalog.
