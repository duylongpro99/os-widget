# What's up for macOS

Menu bar agent app and the shared Swift package `OSWidgetKit`. The app shows as "What's up" and its
bundle is `What's up.app`, so Login Items reads "What's up" too. The Xcode project, targets, scheme,
module, executable and process (`OSWidget`) and the bundle ids (`local.oswidget.*`) keep the older name,
so the Keychain token and the App Group data survive the rename.

- `project.yml` is the XcodeGen spec. The generated `OSWidget.xcodeproj` is not committed.
- `App/` holds the app target: entry point, environment, theme clock, menu bar (Sẻ icon and item list),
  popup, detail window and settings window.
  `App/Widget/` connects the app to the widget (`WidgetWiring`).
- `Widget/` holds the widget extension target `OSWidgetWidget`, embedded in the app.
- `OSWidgetKit/` holds code shared by the app and the widget, and meant for a future iPhone app
  (configuration, local store, sync, cards, theme palettes, widget timeline, deep links).

The Team ID is set once, as `DEVELOPMENT_TEAM` in `project.yml`. The App Group
(`<TeamID>.os-widget`) and `AppGroupID` in `Info.plist` derive from it, so changing teams is a
one-line edit.

## Test the package

```sh
cd apps/macos/OSWidgetKit
swift test
```

## Generate and build the app

```sh
cd apps/macos
xcodegen generate

# Signed build with the Personal Team (needed to run the app with its entitlements)
xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates build

# Compile-only check, no signing
xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug \
  -derivedDataPath /tmp/oswidget-dd CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY="" build
```

## Look and feel

- **Palettes.** Five soft palettes (Sương sớm, Trà xanh, Biển lặng, Hoàng hôn dịu, Oải hương) follow the
  time of day in slots 05–09, 09–13, 13–17, 17–20 and 20–05, shuffled once per day, with light and dark
  variants. The popup, list, detail window and widgets all read the same one (`OSWidgetKit/Theme/`).
- **Sẻ icon.** The menu bar icon is Sẻ, a round sparrow drawn at 22 pt from `SparrowGeometry`. It has
  six states, plays one animation per state change, blinks while idle every 2 to 3 minutes, and plays
  nothing under Reduce Motion.
- **App icon.** Sẻ on the "Trà xanh" gradient, in `App/Assets.xcassets/AppIcon.appiconset`. The PNGs come
  from `scripts/render-app-icon.swift` (usage at the top of the script), which draws from the same
  `SparrowGeometry`; rerun it after changing the geometry.
- **List and window.** The newest item is always expanded (capped at 320 pt, "Xem tiếp trong cửa sổ
  lớn" for the rest); other items expand in place. The ⤢ button or a double-click opens the detail
  window, which steps between items with ↑/↓, closes on Esc and remembers its frame.
- **Vocab language.** Settings › "Từ vựng" picks the language of vocab meanings (English or Tiếng Việt),
  stored in the App Group's defaults so the widgets follow it. An item with a translation into that
  language shows its translated meanings and gloss; one without keeps its English meanings. The section
  labels always follow the language the meanings are shown in.
- **Deep links.** `whatsup://item/<id>` opens the list with that item expanded. The widget uses it for taps.

Design and decisions: [architecture](../../docs/architecture.md#giao-diện-whats-up) and the
[PRD](../../docs/prd.md).

## Widgets

The app embeds a WidgetKit extension, `OSWidgetWidget.appex` (bundle id `local.oswidget.app.widget`),
in `Contents/PlugIns/`. It declares two widgets: "What's up" (`WidgetKind.items`; small, medium and
large) and "Từ của giờ này" (`WidgetKind.vocab`; small and medium). They use the same Team ID and App
Group as the app, so they read the same store, and have no network entitlement: only the app talks to
the server. The kind strings shared by both sides live in `OSWidgetKit`; the package itself never
imports WidgetKit. Timelines carry an entry at each palette change, so the colour changes on time, and
the widgets stay readable in the dimmed and accented modes.

To put a widget on the desktop, run the signed app once, then right-click the desktop, choose
"Edit Widgets…", search for "What's up", and drag a size onto the desktop.

## Install on another Mac

The Release build, the copy into `/Applications`, adding the widget, removing a duplicate widget and
launch at login are in the [setup guide](../../docs/setup-guide.md#1-cài-app-trên-một-mac), the one
place that keeps the install commands. The signed app needs no periodic rebuild.

## Configuration

Open the menu bar icon and choose "Cài đặt…". The Worker URL, Supabase URL and publishable key are
stored in the app's `UserDefaults`; the client token is stored in the Keychain (service
`local.oswidget.app`, account `client-token`). No token or key belongs in the repository.
