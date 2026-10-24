# Porting map: AIdol S2 web → iOS

Source: [chimeraHHH/aidol-s2](https://github.com/chimeraHHH/aidol-s2), branch `feat/app-bluetooth-integration`, commit `30f08f9`.

The web app is React + Vite under `app/`, with an Express API under `server/`. On iOS the screens are SwiftUI, shared rules live in the `AIdolCore` package, and networking / Bluetooth stay out of the views.

The extracted web tree is only a local reference (`reference/web/`). It is gitignored because the media archives are large. Every file under `app/public` and `app/src/assets` is copied into `AIdolS2/WebMedia` with its original name. Still images are also imagesets in `Assets.xcassets`. See `FIDELITY.md` for the screen and asset checklist.

## Navigation

The web phone shell draws a fake status bar. The iOS app uses the real status bar and a light color scheme.

| Web route | Web screen | iOS |
| --- | --- | --- |
| `/login` | `LoginPage` | `LoginView` (welcome, register/login, quiz, photo) |
| `/home1` | `Home1Page` (tab 首页) | `HomeView`, tab 首页 |
| `/` | `HomePage` companion chat (tab 陪伴) | `CompanionView`, tab 陪伴 |
| `/trends` | `TrendsPage` (tab 健康) | `HealthView`, tab 健康 |
| `/discover` | `DiscoverPage` (tab 发现) | `DiscoverView`, tab 发现 |
| `/settings` | `SettingsPage` (tab 我的) | `SettingsView`, tab 我的 |
| `/settings/account` | `AccountSettingsPage` | `AccountView` sheet |
| `/weigh` | `WeighPage` | `WeighView` full-screen cover |
| `/notifications` | `PaiNotificationsPage` | `NotificationsView` sheet |
| `/compose` | `PaiComposePage` | `ComposeView` sheet |
| `/search` | `PaiSearchPage` | `SearchView` sheet |
| `/companion` | redirect to `/` | not a separate screen; 陪伴 is the chat tab |
| `/paimomo/*` | redirect to `/home1` | not a separate screen |
| article reader | in-page from discover | `ArticleView` sheet |

Tab bar: `RootView` (`首页 / 陪伴 / 健康 / 发现 / 我的`).

## Auth and accounts

Web auth is `localStorage`, not a server session. A missing legacy session is treated as already logged in. iOS matches that for a first launch: `AppModel.load()` seeds 小林 / 秋秋 (`userId` `33801`) and opens the home tab.

| Web | iOS |
| --- | --- |
| `useAuthSession`, phone 11 digits, password length ≥ 4, any password accepted | `AppModel.login` |
| Register then quiz (cat name, breed, birthday, persona, how the cat addresses you) then optional photo | `LoginView` steps, `finishOnboarding` |
| Fixed 秋秋 plus demo accounts 铲屎官小鱼 `08645`, 团团家长 `10288`, 灰灰的管家 `22017` | `AppCatalog.demoAccounts`, quick login |
| Cannot delete the fixed 秋秋 account | `AppModel.removeAccount` |
| Logout returns to login | `logout()` shows `LoginView` |
| `deviceId` + account id, max 64 characters, sent as `userId` | `AppModel.scopedUserId()` |

Persistence is `Application Support/aidol-s2-state.json` (`PersistedState`), not UserDefaults, except BLE UUID / last peripheral / device mode. The privacy manifest declares UserDefaults reason `CA92.1` for those keys.

## Home, health, discover, settings

| Web behavior | iOS |
| --- | --- |
| Greeting by hour, nest hours, cat face, quick records, weight / age / expense / vaccine / device rows | `HomeView` |
| Expense and vaccine editors | `HomeEditorSheet` |
| Companion video loop, chat bubbles, persona welcome line | `CompanionView`, `ChatBubble.welcome` |
| Speak a bubble in Chinese; if “local privacy” is on and the text contains `kg`, do not speak | `AVSpeechSynthesizer` (`zh-CN`) in `CompanionView.speak` |
| Health score, ideal band, daily / monthly / yearly chart from the bundled sim series (last 14 days, last 12 months, all years), not a calendar window from “today” | `KittenSimFile.summary` / `board`, chart in `HealthView` |
| `deltaFirst` shows the delta before the absolute weight | `HealthView` weight card and insight |
| Lifestyle numbers (nest hours, sleep, activity, visits, energy) are mock, not from the scale | `HealthMath` / `NestPresence`, caption on the health page says so |
| Knowledge / recommend / follow, likes and stars | `DiscoverView` |
| Article page shows the summary the web app has; there is no long body in the source | `ArticleView` |
| Compose prepends a post and the web returns toward discover | `ComposeView` switches to the 发现 tab |
| Search: recent queries plus hot terms | `SearchView` |
| Device mode, live reading, preferences, cat editor, API base | `SettingsView` |
| Account edit, switch, swipe to delete, logout | `AccountView` |

`kittenWeightSim.json` is copied into the app bundle (`AIdolS2/Resources/Data`). Latest sim point is 4.45 kg on 2026-10-17, score 96, grade 优秀. A package test decodes that file.

## Backend

Production web rewrite target: `https://aidol-s2-api.vercel.app`. The iOS default is the same string (`AppModel.apiBase`), editable in 我的. Native apps ignore CORS.

| Call | Web | iOS |
| --- | --- | --- |
| `GET /api/health` | `server/src/routes/health.ts` | `APIClient.health` (available, not shown on a screen) |
| `POST /api/companion/chat` JSON `{ userId, message, history, profile }` | `companionApi.ts`, `routes/companion.ts` | `APIClient.chat`, `AppModel.sendChat` |
| `POST /api/avatar/generate` multipart field `photo`, long timeout | `avatarApi.ts` | `APIClient.generateAvatar`, JPEG 0.85, 15-minute `URLSession` timeout |
| Relative `/generated/...` media URLs | joined to the API origin | `APIClient.mediaURL` |

Profile JSON uses `NSNull` for a missing weight so `JSONSerialization` does not drop the key.

## Bluetooth scale

Web pieces:

| Web file | Role |
| --- | --- |
| `app/src/services/interfaces/IDeviceService.ts` | Device + weigh session surface |
| `app/src/services/serial/scaleProtocol.ts` | GBK lines, parse, assemble, stability lock |
| `app/src/services/serial/ScaleDeviceService.ts` | Session timing, demo vs serial |
| `app/src/services/serial/demoScaleSource.ts` | Scripted frames, noise, split packets |
| `app/src/services/serial/webSerial.ts` | Web Serial transport (browser only) |

iOS:

| Piece | Type |
| --- | --- |
| Same read surface (connect, mode, live reading, weigh session) | `BluetoothScaleService` |
| Parse, GBK/UTF-8 framing, assembler, lock, firmware frame encoder | `AIdolCore` `ScaleProtocol.swift` |
| Empty → climb → settle → leave script, 450 ms, 8% noise bytes `FF 00 7E`, random splits | `DemoScaleSource` |
| Lock timing: live weight, then lock, 600 ms, AI line, 900 ms, done | `WeighLockController` + `ActiveWeighSession` |
| CoreBluetooth central | `BluetoothScaleService` delegate methods |

Protocol facts that the Swift port keeps:

- 9600 8N1 text. The BLE module presents that as notify bytes. The app does not set baud (the module does) and **never writes**.
- Lines split on CR or LF. Swift walks Unicode scalars so a CRLF pair is not treated as one grapheme.
- GBK via `CFStringEncoding` `GB_18030_2000`. An invalid second byte is not consumed with the lead (a stray `0xFF` must not eat the next byte).
- Example frame `身高:1.70m 体重:3.2Kg`, plus a later `BMI值:` line that updates the last reading and does not emit a second reading.
- Weight in grams (`g`) is divided by 1000. Height `cm` / 100, `mm` / 1000.
- A raw number longer than 12 characters, or non-finite, still emits a reading with `weightKg == nil`.
- Empty nest: below **0.3 kg** clears the window.
- Lock: **3** consecutive in-range frames within **0.1 kg**, locked value is the **median** (`sorted[count/2]`), then rounded to 0.01 kg. Out of range (above 30 kg) resets the window.
- Out-of-range copy: `读数 X.X kg 超出猫咪范围，请检查秤是否去皮 / 窝里有没有杂物`.
- Demo weigh restarts the script so the session shows empty → lock.
- BLE weigh, if not connected, tries a silent reconnect of the saved peripheral. If there is no saved peripheral, the error tells the person to connect first.

Hardware note: the current module is **JDY-31 classic Bluetooth SPP**. iOS cannot open that without MFi, so there is no `webSerial` port. `DeviceMode` on iOS is `ble` or `demo` (web was `serial` or `demo`). A locked hardware measurement is stored with source `ble`. Demo locks use source `mock`. The web `serial` source remains on the enum so old records still decode, and the app does not offer it.

BLE defaults, both editable and stored in UserDefaults:

- Service `FFE0`
- Characteristic `FFE1` (subscribe to notify / indicate only)
- Optional “scan all” when the module does not advertise that service
- 16-bit or 128-bit UUID. `CBUUID` equates the short and long forms
- Connect timeout about 12 seconds, with a message that the module must be BLE (HM-10 / JDY-23 class), not JDY-31
- No `bluetooth-central` background mode

Privacy strings in `AIdolS2/Info.plist`: Bluetooth always, Bluetooth peripheral (older iOS), camera, photo library. Microphone and speech-recognition strings are omitted because those features are not implemented. `ITSAppUsesNonExemptEncryption` is false.

## Assets

Copied into the app bundle: login hero, cat avatar, cat hero, weigh kitten, profile banner, scale product, companion poster, companion scene video, qiuqiu still / cutout / loop, health kitten, discover users and posts, knowledge covers, `kittenWeightSim.json`.

Not copied: greenscreen webp/mp4, lick gif, extracted video frames. The asset catalog has a placeholder 1024 icon, launch mark, launch background, and accent `#6B4235`.

## Not ported, or only a stub

| Web | iOS |
| --- | --- |
| Web Serial / classic SPP (`webSerial.ts`, JDY-31) | Impossible without MFi. BLE UART instead. |
| Phone-call button on the companion screen | Alert: not wired. |
| Microphone input | Alert: not wired. Speech synthesis of bubbles is implemented. |
| Plus / attachments in chat | Alert: not wired. |
| Full knowledge-article bodies | The web source only has title, summary, and cover. iOS shows that. |
| Sleep, activity, energy, nest hours, nest visits | Still mock formulas, labeled as estimates. |
| Server-side LLM and avatar pipeline | Not reimplemented. The app calls the existing HTTP API. |
| Fake in-app status bar | Omitted. |

## Tests

`Packages/AIdolCore/Tests/AIdolCoreTests/ScaleProtocolTests.swift` covers the firmware fixtures (every byte split, GBK Chinese, 3.2 kg), UTF-8 mixed line endings, legacy `H`/`G`/`W` lines, BMI placeholder and `Test Ok!`, overflow at 4096, hex rejection, noise byte `0xFF`, grams and over-long numbers, median lock (4.20 / 4.21 / 4.30 → 4.21), empty-nest reset, the weigh phase sequence, and decoding `kittenWeightSim.json`.
