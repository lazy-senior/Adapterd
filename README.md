# Adapterd

Adapterd is a small macOS menu bar app for keeping an eye on local network adapters and nearby Wi-Fi networks.
<img width="328" height="351" alt="image" src="https://github.com/user-attachments/assets/de4b4fc2-4756-43bf-b520-191f87c3804e" />

The idea is simple: instead of opening System Settings every time I want to check what is around me, Adapterd puts the useful bits in the menu bar. It shows Wi-Fi networks, separates known networks from the rest, lists wired adapters, and gives quick access back to macOS Wi-Fi settings when the built-in tools are still the right place to go.

## What it does right now

- Lives in the macOS menu bar.
- Shows nearby Wi-Fi networks.
- Shows known Wi-Fi networks separately when macOS reports them.
- Shows the currently connected Wi-Fi network.
- Lets you start connecting to a Wi-Fi network and enter a password.
- Lists Ethernet, Thunderbolt, and other network interfaces.
- Opens the macOS Wi-Fi settings panel from the app.

## Requirements

- macOS
- Xcode
- Location permission enabled for the app

macOS requires location permission before apps can read Wi-Fi network names. If the Wi-Fi list looks empty or network names are missing, check the app's location permission first.

## Running the app

Open the project in Xcode and run the `Adapterd` scheme.

The app uses `MenuBarExtra`, so it does not open a normal app window. Look for the Adapterd icon in the menu bar after launch.

## Project layout

Most of the app is split into two areas:

- `MenuBarExtraViews/` contains the SwiftUI views for the menu bar UI.
- `Networking/` contains the CoreWLAN and SystemConfiguration code used to scan Wi-Fi networks and read network adapter information.

## Notes

This is still a focused utility rather than a full network manager. macOS owns the real network configuration, and Adapterd mostly tries to make the common checks faster from the menu bar.
