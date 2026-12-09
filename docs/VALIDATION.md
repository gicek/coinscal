# Validation

What is verified and what still needs a manual check. Update this file when a check runs or a change adds manual work.

## Automated Checks

Last run Dec 9, 2026.

| Check | Result |
|---|---|
| `make test-mac` | Localization guards, catalog and release notes validation, 147 unit tests in 17 suites: pass |
| `make test-site` | Localization guards (7 files), 12 offline checks: pass |
| `make test-release` | 4 offline checks: pass |
| `make mac-check-sources` | All 4 price and 3 exchange rate sources respond. Both fixed-day modes return BTC and ETH changes from each price source. All 446 queried symbols are priced, plus locally priced USDT. Failover passes. Two cross-source price differences were reported as warnings. |
| CI configuration | Linux hygiene, localization, release and website checks. The new macOS job runs Swift tests and checks the generated project. |

## Verified on a Real Mac

macOS 27.2.1 with a debug build, unless noted.

- Menu bar price, panel, right-click menu, and all Settings panes; settings survive an upgrade; instant language switching; no alerts on currency changes; notifications; login item; delisted and renamed coins (macOS 26, 1.0).
- Panel: toggles reliably from the status item with a trackpad; closes on outside clicks, Esc, right click, app switching, and Settings; opens from `coinscal://popover`; looks like the system popover in light mode.
- Opening the panel leaves the frontmost app active (Finder stayed frontmost); the panel closes on another app activating, a second click, Esc, and an outside click; a widget URL still opens it; Settings opened from the panel appears in front of the active app.
- Right-click menu shows text only.
- Notch alerts (Dec 9, 2026, built-in touch screen display plus two external displays): "Preview" opens the island on all three displays, growing from the pill on the built-in display and dropping in from the top edge on the external ones, then collapses after about 5 seconds. It shows the logo, name, change, price, and alert sentence. "Play Sound" matches the system notification sound. With alerts off, the Watchlist pane shows the alerts-off notice.
- Menu bar price stays sharp on an inactive display, with and without a background.
- The app no longer requests periodic widget reloads (none in 6 minutes, down from one every 5 minutes); "Coinscal" and "Coinscal Debug" widgets coexist.
- Desktop ticker: level, click-through, positioning across displays, and persistence (macOS 26).
- Watchlist: keyboard focus fits inside the reorder handle, which exposes Move Up and Move Down actions to accessibility tools.
- Website preview: live prices in the desktop and 390 px layouts. Keyboard changes retain focus in the demo settings.
- Settings panes: General (launch, language, prices, updates), Display (menu bar and desktop ticker, with the Position row), Watchlist ("Price Alerts" in the header), and About as a grouped form. The app menu's "Settings" item opens the Settings window, not an empty one.
- General → Prices: the native menu lists Rolling 24 Hours, Midnight (UTC+0), and Midnight (UTC+8) in order. The selected item is checked after switching to UTC+8. The desktop website preview switches to UTC+8 and shows its day-change heading and live BTC and ETH percentages.
- Display → Menu Bar: the symbol switch defaults to on. Icon mode disables the price controls, and switching back retains the symbol choice. Turning off price coloring disables the color scheme menu. In the website preview, the symbol switch updates the menu bar price immediately.
- AppKit badge render: `BTC 64,750` measures 90 × 22 pt with a background and `64,750` measures 61 × 22 pt. The width without a background is 74 pt and 45 pt respectively.
- Update checks request the feed of the in-app language (`appcast.en.xml` in English, `appcast.zh-Hans.xml` after switching to Simplified Chinese).
- Release: 1.3.0 (build 5) published Dec 9, 2026: notarized zip and DMG pass `spctl`; the archives and `Coinscal.dmg` on `dl.coinscal.app` match the local builds byte for byte; `appcast.xml` lists notes in three languages and each `appcast.<lang>.xml` only its own; GitHub Release `v1.3.0` carries the zip and DMG.
- Release: 1.2.0 (build 4) published Nov 18, 2026: notarized zip and DMG pass `spctl`; the archives and `Coinscal.dmg` on `dl.coinscal.app` match the local builds byte for byte; `appcast.xml` lists notes in three languages and each `appcast.<lang>.xml` only its own; GitHub Release `v1.2.0` carries the zip and DMG. The website is deployed with the "Show Badge" label.
- Release: 1.1.0 (build 3) published Nov 18, 2026: notarized zip and DMG pass `spctl`; the archives and `Coinscal.dmg` on `dl.coinscal.app` match the local builds byte for byte; `appcast.xml` lists notes in three languages and each `appcast.<lang>.xml` only its own; GitHub Release `v1.1.0` carries the zip and DMG. The website is deployed with the demo fixes.

## Pending

**Widgets**
- With widgets placed, switch the price change basis and compare the next rendered entry with the menu bar panel. At each selected midnight, check that the next entry uses the new day while the desktop ticker and app panel keep showing prices.
- With a widget placed, the update time keeps advancing through the evening and the next day.
- Changing the display currency, language, or menu bar coin updates placed widgets soon after.
- The gallery preview shows the user's coins with live prices, and offline falls back to sample prices.
- All sizes in light, dark, and monochrome modes.

**Panel and menu bar**
- Turn "Show Coin Symbol" off in Price mode. Check the native menu bar in plain text and with a colored background. VoiceOver should identify the coin in both price formats.
- With a real mouse, the panel's buttons ("Settings", "Manage Watchlist", "Quit", "Add Coins", "Update Available") work on the first click, from the status item and from a widget.
- The panel's look in dark mode, and on macOS 14.
- VoiceOver reads the panel and its rows.
- The panel over a full-screen app and on a display without a menu bar.
- With a real click on the panel's gear, Settings comes to the front and becomes active.
- The colored price without a background on an active display; the background with coloring off on light and dark menu bars; a non-Retina display.
- The right-click menu shows no icons on macOS 14 and 26.

**Notch alerts**
- On the touch screen MacBook Pro, the collapsed island stays inside the pill cutout at the start and end of the animation, with no black edge around the camera. If it shows, adjust the pill estimate in `NotchAlertGeometry.Layout`.
- On a MacBook with the classic notch: the island hangs from the notch, and its content sits below it.
- Hovering keeps the island open while Coinscal is inactive; clicking it opens the panel on the first click.
- "Show On": "Active Display" follows the pointer, and "Main Display" uses the display with the menu bar. Displays added or removed while the island is open.
- Over a full-screen app and on another Space; with "Reduce motion"; with VoiceOver; several alerts in one polling round.
- With Settings in front, "Preview" in "System Notification" style shows a banner with sound.
- General → Price Alerts in all three languages, with the controls disabled while alerts are off; "Turn On" in the Watchlist notice; switching to "System Notification" asks for permission.

**Settings and desktop ticker**
- On a real Mac, verify that an absolute alert amount, proposed or entered, shows the decimals for its magnitude and that the field waits for the selected currency’s rate. Check reorder with the keyboard and VoiceOver.
- Settings layout and title bar in all three languages, and on macOS 14 and 15.
- Not yet checked by hand: the notifications-off notice and its "Open System Settings" button, hover delete and the row context menu with a real mouse, the Custom color rows, and the empty watchlist's "Add Coins".
- Add panel: hover and click to remove and re-add; Return adds the first result.
- Desktop ticker: resizing in place when text size or the watchlist changes, at most 16 coins, pulled back on screen near the bottom edge, readability over a dark wallpaper.

**Updates and release**
- An update from 1.0.1 to 1.1.0 end to end: release notes in the system language (1.0.1 reads `appcast.xml`), relaunch, settings and widgets intact.
- From 1.1.0 on, release notes appear in the in-app language, including after switching languages (first testable with the next release).
- "Automatically Install Updates" is grayed out while automatic checks are off and installs a found update when Coinscal quits; the "Update Available" reminder returns after a relaunch.
- A scheduled check shows "Update Available" without opening a window; a tampered archive is rejected; offline checks stay silent.
- First launch from the DMG on another Mac is not blocked by Gatekeeper.

**Website**
- Safari on macOS and iOS: glass panel, `light-dark()` colors, menus.
- Lighthouse ≥ 90 in all four categories.
