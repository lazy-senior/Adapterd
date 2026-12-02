# Adapterd – TODOs & Improvements

Review of `main` at `a4c0514` (2026-11-22). **P0 items fixed on 2026-11-22; most P1–P3 items on 2026-12-02** (see the status note under "Does it work?").

## What the app does

A macOS menu bar utility (`LSUIElement`, no Dock icon) built with SwiftUI and AppKit:

- `StatusBarController` creates an `NSStatusItem` whose icon reflects Wi-Fi signal strength and SSID, and shows an `NSPanel` with `MenuBarContentView` when clicked.
- `NetworkMonitor` polls every 10 s. It reads interfaces (SystemConfiguration + `getifaddrs`), scans Wi-Fi (CoreWLAN), reads the current connection, gets gateway/DNS (by shelling out to `networksetup`) and measures TCP latency to the gateway. It also keeps a 60-sample RSSI history and sends notifications for weak signal and disconnects.
- The UI has two tabs. **Wi-Fi** shows connection details, a signal chart, known networks, nearby networks and a link to Settings. **Ethernet** groups adapters into Ethernet / Thunderbolt / Other.
- The UI is localized (English and German) with a hand-rolled `Loc` dictionary.

## Does it work?

**No. `main` does not compile.** Built with Xcode 26 (`xcodebuild -scheme Adapterd`):

| # | Error | Location |
|---|-------|----------|
| 1 | `'self' used before all stored properties are initialized`: instance helpers are called inside `init` | `Adapterd/Networking/NetworkInterfaceInfo.swift:33-35` |
| 2 | `missing return in closure expected to return 'NSEvent?'` | `Adapterd/StatusBarController.swift:110-114` |
| 3 | `cannot find 'selectedAdapter' in scope`: should be `onSelect: onSelect` | `Adapterd/MenuBarExtraViews/AdapterRowView.swift:19` |

After patching these 3 in a throwaway copy, the build **succeeds**. The app launched and ran for 20 s without crashing. A `sample` of the process showed the problems below.

**CI is also broken:** `.github/workflows/swift.yml` runs `swift build` / `swift test`, but there is no `Package.swift`. Every push fails.

> **Status after the P0 fixes:** builds cleanly with Xcode 26 (only the two pre-existing `@Previewable` preview warnings remain). The app was ad-hoc signed with the real entitlements (sandbox on) and ran without crashing. A 12 s `sample` showed **no** Wi-Fi scan, `getifaddrs`, SCDynamicStore or latency work on the main thread, and no sandbox denials were logged.
> **Not verified yet:** the menu bar UI itself (icon and SSID label, panel layout, password entry, the location prompt). The shell had no Screen Recording permission, so check these by hand. Also not verified: whether the new CI workflow passes on GitHub's `macos-26` runner.

---

## P0 – Blockers / correctness ✅

- [x] **Fix the 3 compile errors above.** Make the `getifaddrs` helpers `static`, add `return event` in the key monitor, and pass `onSelect` through in `AdapterRowView`.
- [x] **All networking runs on the main thread.** The project sets `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, so `NetworkManager` is implicitly `@MainActor`. The `Task.detached { await NetworkManager... }` calls in `NetworkMonitor.refresh()` (`NetworkMonitor.swift:56-66`) hop straight back to main. The sample confirmed `scanForNetworks` and `Process.waitUntilExit` (networksetup) running on the main thread. On top of that, `latencyMillis` blocks main for up to **3 s** with a semaphore (`NetworkManager.swift:224`), and `connect()` calls the blocking `associate` on main (`NetworkManager.swift:160`). The UI freezes on every refresh.
  - Fix: mark `NetworkManager` `nonisolated` (or make it an `actor`), make `latencyMillis` truly `async` (continuation instead of semaphore), and move `wifiServiceName()`/`networkInfo()` off main too.
  - *Done:* `nonisolated enum NetworkManager`. One `NetworkSnapshot.capture()` runs in a detached task. `latencyMillis` and `connect` are `@concurrent async` with no semaphore (2 s timeout), and refreshes can't overlap.
- [x] **Gateway and latency never show on English systems.** `wifiServiceName()` matches `"wifi"`/`"wlan"`, but the service is called `Wi-Fi` → lowercased `wi-fi` (`NetworkManager.swift:182`). Checked on this machine: services are `Thunderbolt Bridge`, `Wi-Fi`, `iPhone`, so this returns `nil`. Better: match on interface type (`kSCNetworkInterfaceTypeIEEE80211`) or read the router/DNS from `SCDynamicStore` (`State:/Network/Global/IPv4`, `State:/Network/Service/<id>/DNS`) instead of spawning `networksetup`.
  - *Done:* `NetworkManager.serviceInfo(forBSDName:)` finds the service whose `IPv4.InterfaceName` matches the Wi-Fi BSD name. `networksetup` is no longer used.
- [x] **Connecting to Wi-Fi is impossible.** `wifiPasswordView(for:)` is defined but never used (`MenuBarContentView.swift:158`). Clicking a network sets `pendingWifiNetwork`, which only *hides* the lists (`:66`), so the panel goes blank with no way back.
  - *Done:* the password step is shown (open networks skip the field). The connected network can't be re-selected. Connecting rescans by SSID off the main thread.
- [x] **No network list when disconnected.** If `wifiDetail == nil`, only "Not connected" is shown (`MenuBarContentView.swift:97`). That is exactly when you need the list to connect.
- [x] **Location permission is never requested.** `requestLocationAuthorizationIfNeeded()` exists but nothing calls it. Without it macOS returns `nil` SSIDs, so the lists stay empty, the app reports "not connected" and the icon shows `wifi.slash`. Call it at startup, add a `CLLocationManagerDelegate` to refresh when authorization changes, and show a "Grant location access" hint in the UI when access is denied.
  - *Done:* `LocationPermission` requests access at launch, triggers a refresh when access changes, and the Wi-Fi tab shows an "Allow" button or a "Privacy Settings" link.
- [x] **The app can't be quit.** It's an `LSUIElement` app with no Quit button or menu. Add a Quit item (and ideally Settings…).
  - *Done:* footer "Quit Adapterd" button (⌘Q). A Settings window is still open (see feature ideas).
- [x] **Panel positioning is wrong.** `button.convert(button.bounds, to: nil)` returns *window* coordinates, not screen coordinates (`StatusBarController.swift:96`), so the panel lands near the left edge. Use `button.window?.convertToScreen(...)` and the button's screen, not `NSScreen.main`.
- [x] **The panel doesn't dismiss and leaks key monitors.** `closePanel()` sets `eventMonitor = nil` without `NSEvent.removeMonitor` (`:88`), so each open adds another monitor. A local monitor on a non-activating panel also rarely receives Esc, and clicking outside doesn't close the panel. A borderless `.nonactivatingPanel` can't become key either, so a `SecureField` in it can't take typing.
  - **Recommended:** replace the whole `NSStatusItem` + `NSPanel` setup with `MenuBarExtra { … }.menuBarExtraStyle(.window)`. The README already says that's what's used. It gives correct positioning, outside-click dismissal, key focus and Esc for free, and removes the fake `WindowGroup { EmptyView() }` (`AdapterdApp.swift:11`). Right now startup also depends on that invisible window's `onAppear`.
  - *Done:* `MenuBarExtra(.window)` with a live `MenuBarLabel`. Startup moved to `AppDelegate.applicationDidFinishLaunching`, and `StatusBarController.swift` is deleted.
- [x] **Fix CI.** Replace `swift build` with `xcodebuild -project Adapterd.xcodeproj -scheme Adapterd -destination 'platform=macOS' build` (plus `test` once tests exist). Pin a runner/Xcode version that supports the deployment target.
  - *Done:* `xcodebuild` on `macos-26` with the latest stable Xcode. Not yet run on GitHub.

## P1 – Functional bugs & UX

- [x] **The Wi-Fi toggle is fake.** It only hides the UI (`NetworkMonitor.swift:46`, with a comment admitting it). Either remove it, or drop the sandbox and use `CWInterface.setPower(_:)` (fine if not shipping on the Mac App Store). A toggle that doesn't toggle is confusing.
  - *Done:* removed. The tab shows the real radio state (`powerOn()`) and links to the Wi-Fi settings when it's off.
- [x] **Network list order jumps around.** `Array(Set<CWNetwork>)` has no stable order (`WifiListView.swift:22`). Sort by connected first, then RSSI, then SSID.
  - *Done:* `NetworkSelection.displayOrder`.
- [x] Known networks appear in both "Known" and "Networks". Remove known ones from the second list.
  - *Done:* Personal Hotspots also get their own section on top, like the system Wi-Fi menu.
- [x] `knownSeenWifiNetworks` calls `NetworkManager.knownWiFiNetworks()` once **per network, on every render** (`MenuBarContentView.swift:152`). Cache the profile SSIDs in `NetworkMonitor` instead.
- [x] **Adapters are grouped by localized display-name substring** (`"Ethernet"`, `"Thunderbolt"`, `MenuBarContentView.swift:126-143`). Group by `SCNetworkInterfaceGetInterfaceType` / BSD name instead.
  - *Done:* `AdapterCategory` uses the interface type (Thunderbolt ports report "Ethernet", so the brand name is still checked).
- [x] **Hardcoded UI strings bypass localization:** `"Kanal \(channel)"` (`MenuBarContentView.swift:278`, even though `Loc.Detail.channel` exists), `"Andere Adapter"` (`:141`), `"Ethernet"` and `"Thunderbolt"` section titles.
- [x] Typo: `"Schaches Signal"` → `"Schwaches Signal"` (`Localization.swift:112`).
- [x] `"2 GHz"` → `"2.4 GHz"` (`WifiRowView.swift:60`, `NetworkManager.swift:260`).
- [x] **Hardcoded white text** (`.foregroundStyle(.white)` in `SelectableRowView.swift:53`, `.foregroundColor(.white)` in `MenuBarContentView.swift:95`) is invisible in light mode. Use `.primary`.
- [x] The latency check connects to the **gateway on TCP 443**. Many routers don't listen there, so the result is either "no value" or a 3 s timeout. Consider TCP 53/80 to the gateway with a fallback, an ICMP-style probe, or a public host (and label which one).
  - *Done:* ports 53/80/443 in parallel, a refused connection counts as a round trip, cancellable. On IPv6-only networks (CLAT placeholder `192.0.0.1`, e.g. iPhone hotspot) the IPv6 router is probed instead.
- [x] Weak-signal notifications flap around the −75 dBm threshold. Add hysteresis and/or a minimum duration. The "disconnected" notification also fires when location access is lost or Wi-Fi is turned off on purpose.
  - *Done:* `WeakSignalDetector` (2 samples below −75 dBm, recovers at −70 dBm). The disconnect notification is skipped when Wi-Fi is off or location access is missing.
- [x] The status item has a fixed width of 30 pt but also sets the SSID as its title (`StatusBarController.swift:24`), so the text is clipped. Use `NSStatusItem.variableLength`, or make showing the SSID a setting.
  - *Done:* obsolete with `MenuBarExtra`.
- [ ] `NetworkInterfaceInfo` is used as the selection identity, but it's `Hashable` over IP and up/down state, so the selection is lost whenever an address changes. Use `bsdName` as the ID. Selecting an adapter currently does nothing anyway: either show adapter details or drop the selection.
- [ ] IPv6 shows the *first* address found, usually link-local `fe80::…`. Prefer global addresses, or list them all.
- [x] *(removed along with `networksetup`)* `getAdapters()` returns the error message *as an adapter name* on failure (`NetworkManager.swift:63`).
- [x] Force casts `as! [SCNetworkInterface]` / `as! [CWNetworkProfile]` (`NetworkManager.swift:30`, `:135`). Use `as?` with a fallback.
- [ ] The copy-SSID button gives no feedback. Add a brief checkmark.
- [ ] Hidden networks (empty SSID) are silently dropped. Possibly show a "Other network…" entry.

## P2 – Code quality / architecture

- [ ] Remove dead code: ~~`currentWiFiInfo()`~~ and ~~`wifiPasswordView`~~ are done. `connectedWifi` is still left (it can be derived from `wifiDetail`).
- [x] Deduplicate the signal-bar thresholds and band-label logic (`WifiRowView` vs `NetworkManager`). Put them in one `extension CWNetwork` / `CWChannel`.
  - *Done:* `SignalStrength` / `WiFiBand` in `NetworkLogic.swift`.
- [ ] `NetworkInterfaceInfo` calls `getifaddrs` **3 times per interface**. Walk the list once in `getNetworkInterfaces()` and build a `[bsdName: (v4, v6, flags)]` map.
- [ ] Replace the hand-rolled `Loc` dictionaries with a **String Catalog** (`Localizable.xcstrings`). You get Xcode tooling, pluralization and missing-translation warnings.
- [ ] Use an enum for the tab selection instead of the `"wifi"`/`"ethernet"` strings.
- [x] Replace the `Timer` with a cancellable `Task` loop (`while !Task.isCancelled { …; try await Task.sleep(for: .seconds(10)) }`). (The timer now captures `self` weakly.) Consider polling faster while the panel is open and slower (or not at all, apart from signal and notifications) while it's closed.
  - *Done:* the expensive scan now runs only while the panel is open (`PanelVisibilityObserver`); with the panel closed only the current connection is read. The `Timer` itself is still there.
- [ ] React to changes instead of only polling: `NWPathMonitor` for reachability, `CWEventDelegate` (`ssidDidChange`, `linkDidChange`, `linkQualityDidChange`) and `SCDynamicStore` notifications.
- [ ] Consider migrating from `ObservableObject`/`@Published` to `@Observable` (available since macOS 14, the new target).
- [ ] Turn on Swift 6 language mode. It's at 5.0, and there's already a warning that becomes an error in Swift 6 (`NetworkMonitor.swift:65`).
- [ ] Fill the empty `#Preview {}` blocks or delete them. ~~`@Previewable` warnings~~ fixed.
- [ ] Replace `print` with `os.Logger`.
- [x] File header says `StatusBarItem.swift`; the file is `StatusBarController.swift`.
  - *Done:* file deleted.

## P3 – Project / repo hygiene

- [x] Add a `.gitignore` (Xcode template) and **untrack `xcuserdata/`** (`Adapterd.xcodeproj/xcuserdata/...` is committed).
- [x] `SUPPORTED_PLATFORMS` includes iOS and visionOS, and there are iOS-only Info.plist keys, but the code is AppKit/CoreWLAN only. Restrict to `macosx`.
  - *Done:* plus the iOS-only Info.plist keys and the unused Bluetooth/App Groups settings removed.
- [x] `MACOSX_DEPLOYMENT_TARGET = 26.5` is very high for a small utility. Nothing obviously needs more than macOS 14/15 (Charts needs 13), so lowering it would reach more users. Decide deliberately.
  - *Done:* lowered to 14.0. Building still needs Xcode 26.
- [x] Remove the unused `ENABLE_USER_SELECTED_FILES = readonly` entitlement setting. ~~Re-check `networksetup` under the sandbox~~ (no longer used; reads come from `SCDynamicStore`).
- [x] Add unit tests (there is no test target). Good first candidates: `parseNetworkInfo`, `preferredNetworksBySSID`/`isPreferred`, the signal-bar thresholds and the adapter grouping. Wrap CoreWLAN/SC calls behind a protocol so `NetworkMonitor` can be tested with fakes.
  - *Done:* `AdapterdTests` (Swift Testing, 28 tests) for the logic in `NetworkLogic.swift`, plus a shared scheme. `NetworkMonitor` is not covered yet (it would need protocol-based fakes).
- [x] Update the README. The `MenuBarExtra` claim is now true; it should also mention notification permission, the Ethernet tab, the signal chart and how to quit.
- [ ] Add an app icon (`AppIcon.appiconset` is empty) and a LICENSE.

## New findings (2026-12-02)

- [ ] **Verify Personal Hotspot detection on a real iPhone hotspot.** It relies on an undocumented Apple beacon element (tag 221, OUI `00:17:F2`, type `0x06`) and only works with location access (without it CoreWLAN returns no beacon data). The section/icon could not be checked here.
- [ ] Without location access the SSID is hidden, so the app can't tell whether Wi-Fi is connected. The panel now hides "Not connected" and the menu bar shows a neutral `wifi` icon, but the RSSI (which is still readable) could be shown too.
- [ ] Still check by hand: opening/closing the panel from the menu bar, the password step, the location prompt.

## Feature ideas

- Launch at login (`SMAppService.mainApp`).
- Settings window: refresh interval, notification toggles and thresholds, show SSID in the menu bar.
- Per-adapter details: MTU, link speed, media, DHCP lease, router, DNS, search domains, and copy buttons for each.
- Public IP and VPN/`utun` detection.
- Quick actions: renew DHCP lease, open Wireless Diagnostics, copy a diagnostics summary to the clipboard.
- Signal chart: show the threshold lines and keep history across panel opens. It already persists while the app runs; consider longer windows.
- Keyboard navigation of the network lists.
