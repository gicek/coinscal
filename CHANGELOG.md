# Changelog

Notable changes to the Coinscal app, newest first. Versions follow `MARKETING_VERSION` in `Apple/project.yml`.

## 1.3.0 — 2026-12-09

### Fixed

- Price alerts show as banners while the Settings window is in front, instead of going straight to Notification Center.

### Added

- Notch alerts: in Settings → General → Price Alerts, choose "Notch" to show alerts as an island that grows out of the notch or pill-shaped cutout, or drops in from the top edge on other displays. Choose the displays and whether to play a sound; "Preview" shows a sample alert.

### Changed

- Above / Below amounts use 2 decimals from 100, 4 below 100, and 4 significant digits below 0.01. After firing, they alert again only once the price has moved 0.5% back past the threshold.
- The menu bar panel uses the background material of the system's menus.
- "Show Badge" is on by default for new installs.
- The price alerts switch moves from the watchlist header to Settings → General → Price Alerts, as "Enable Price Alerts". While alerts are off, the Watchlist pane shows a notice with "Turn On".
- The coin catalog is refreshed: 436 searchable coins.

## 1.2.0 — 2026-11-18

### Fixed

- The app menu's "Settings" item (⌘,) opens the Settings window instead of an empty window.
- Menu bar price badges use white text on the same rise and fall colors used for price text.
- Absolute price alerts preserve entered decimals and ignore exchange-rate-only changes.
- Older quotes are marked per coin in the panel, widgets, and desktop ticker.
- The desktop ticker limits its height to the available screen space.
- Very small positive prices stay visible in the menu bar and panel.
- Opening the menu bar panel no longer takes the active state from the frontmost app.
- The menu bar panel has a thin outline like system popovers, instead of a doubled border.

### Added

- Choose whether the menu bar price includes the coin symbol. The symbol is shown by default.
- Choose rolling 24-hour change, UTC+0 midnight, or UTC+8 midnight in Settings → General → Prices.
- "Automatically Install Updates" in Settings → General → Updates, off by default.
- The Watchlist pane warns when price alerts are on but macOS has notifications for Coinscal turned off, with a button to open System Settings.

### Changed

- Reorganize Settings into General, Display, Watchlist, and About. Update options move from About to General, the menu bar and desktop ticker options get their own Display pane, and the "Price Alerts" switch moves to the watchlist header. About uses the same grouped layout as the other panes.
- In the watchlist, the delete button appears on hover; right-click a row to delete it as well.
- Group the menu bar options by what they control and show the color scheme in a drop-down menu.
- Reduce the horizontal padding on menu bar price badges.
- Stale quotes in the menu bar panel show the time they were last fetched.
- The "Update Available" reminder stays after a relaunch until you open the update window or install the update.
- The coin catalog is refreshed: 446 searchable coins.

### Development

- Debug builds check for updates only on request.

## 1.1.0 — 2026-11-18

### Fixed

- Clicking the menu bar item now closes the panel on macOS 27; before, the panel disappeared and reopened.
- Widgets keep updating through the day. The app used to request a widget reload every 5 minutes, which used up the system's daily budget and stopped widgets, often by the evening.
- The menu bar price stays sharp on a display that isn't active.
- The right-click menu shows no icon next to "Settings" on macOS 27.
- A widget's own price request gives up after 15 seconds and shows the last prices instead of failing the refresh.

### Changed

- Release notes for updates follow the in-app language instead of the system language.
- The widget gallery previews your own coins with live prices instead of sample data.
- The app writes widget data only while a widget is placed.
- The right-click menu no longer has "About Coinscal"; it remains in Settings.
- The panel is drawn by Coinscal instead of a system popover, with the same size, material, and placement.
- The coin catalog is refreshed: 447 searchable coins.

### Development

- Debug builds are a separate app, "Coinscal Debug", that runs next to an installed copy.
- Builds and tests require Xcode 27.

## 1.0.1 — 2026-10-16

### Changed

- Desktop ticker: one layout whose height fits up to 16 coins, a "Large" text size, and white text with a soft shadow below 20% background opacity, so changes stay readable on light wallpapers.
- Watchlist: click an added coin in the add panel to remove it. Recommended coins are BTC, ETH, BNB, SOL, ZEC, HYPE, BCH, LTC, UNI, and AAVE.
- Fewer requests to price sources: coins an exchange doesn't list are left out of its requests for 30 minutes, rate-limited sources are paused until their limit passes, and the app and widgets share one exchange rate table.
- Price and exchange rate responses are no longer stored in the URL cache.
- Buttons and menu items no longer end with an ellipsis.
- The About pane credits ExchangeRate-API, as its terms require.

### Fixed

- No icon next to "Settings" in the right-click menu on the first launch.

## 1.0 — 2026-10-16

First public release.

- Menu bar price of a chosen coin, colored by 24h change, with an optional background, or the app icon only.
- Watchlist panel with prices and 24h change; watchlist of about 450 coins with search, recommendations, drag reordering, and automatic replacement of migrated coins.
- Price alerts per coin: above, below, or a percentage change.
- "Coin Price" and "Watchlist" widgets for the desktop and Notification Center.
- Desktop ticker: a click-through price list pinned to the desktop.
- 12 display currencies; English, Simplified Chinese, and Traditional Chinese.
- Price failover across Binance, OKX, and Bybit, and exchange rate failover across three sources.
- In-app updates with Sparkle.
- Developer ID-signed, notarized zip and DMG.
