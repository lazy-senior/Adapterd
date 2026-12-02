# Adapterd

Adapterd is a small macOS menu bar app for keeping an eye on local network adapters and nearby Wi-Fi networks.
<img width="328" height="351" alt="image" src="https://github.com/user-attachments/assets/de4b4fc2-4756-43bf-b520-191f87c3804e" />

## What it does right now

- Lives in the macOS menu bar. The icon shows the Wi-Fi signal (or the Personal Hotspot symbol) and the current network name.
- **Wi-Fi tab**
  - Current connection: signal (dBm), channel, band, gateway and gateway latency.
  - Signal history chart (last ~10 minutes).
  - Nearby networks in three sections, like the system Wi-Fi menu: Personal Hotspot, Known Networks, Other Networks. Sorted by signal, connected network first.
  - Join a network (password prompt for secured networks).
  - Link to the macOS Wi-Fi settings.
- **Ethernet tab**: Ethernet, Thunderbolt and other adapters with IPv4/IPv6 and MAC address.
- Notifications when the Wi-Fi connection drops or the signal stays weak.
- English and German UI.

## Requirements

- macOS 14 Sonoma or later
- Xcode 26 to build
- **Location access**: macOS only reveals Wi-Fi network names to apps with location access. Adapterd asks on first launch. If you declined, the Wi-Fi tab shows a link to the privacy settings.
- **Notifications** (optional) for the disconnect and weak-signal alerts.

## Running the app

Open the project in Xcode and run the `Adapterd` scheme, or build from the terminal:

```bash
xcodebuild -project Adapterd.xcodeproj -scheme Adapterd -destination 'platform=macOS' build
```

The app uses `MenuBarExtra`, so it does not open a normal app window and has no Dock icon. Look for the Wi-Fi icon in the menu bar after launch. To quit, open the panel and click **Quit Adapterd** (⌘Q).

## Tests

```bash
xcodebuild -project Adapterd.xcodeproj -scheme Adapterd -destination 'platform=macOS' test
```

The tests (Swift Testing) cover the pure logic in `Networking/NetworkLogic.swift`: signal thresholds, choosing the best access point per network, list ordering, adapter grouping, Personal Hotspot detection and notification rules.

## Project layout

- `MenuBarExtraViews/` contains the SwiftUI views for the menu bar panel.
- `Networking/` contains the CoreWLAN and SystemConfiguration code:
  - `NetworkManager` wraps the blocking system calls (always run off the main thread).
  - `NetworkMonitor` refreshes every 10 seconds. While the panel is closed it only reads the current connection; the Wi-Fi scan, adapter list and latency check only run while the panel is open.
  - `NetworkLogic` holds the testable decision logic.
  - `LocationPermission` handles the location prompt.
- `AdapterdTests/` contains the unit tests.

## Notes

This is still a focused utility rather than a full network manager. macOS owns the real network configuration, and Adapterd mostly tries to make the common checks faster from the menu bar.

Personal Hotspots are recognized by an Apple-specific element in their Wi-Fi beacon. Apple doesn't document it, so detection may miss some devices.
