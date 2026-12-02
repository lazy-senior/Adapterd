//
//  Localization.swift
//  Adapterd
//

import Foundation

enum Loc {
    private static let language: String = Locale.current.language.languageCode?.identifier ?? "en"

    static func t(_ key: String) -> String {
        switch language {
        case "de":
            return translations.de[key] ?? key
        default:
            return translations.en[key] ?? key
        }
    }

    enum Picker {
        static var title: String { t("Adapter") }
        static var wifi: String { t("Wi-Fi") }
        static var ethernet: String { t("Ethernet") }
    }

    enum WiFiTab {
        static var knownNetworks: String { t("Known Networks") }
        static var networks: String { t("Networks") }
        static var personalHotspot: String { t("Personal Hotspot") }
        static var settingsLink: String { t("Wi-Fi Settings ...") }
    }

    enum Connect {
        static var passwordPlaceholder: String { t("Password") }
        static var cancel: String { t("Cancel") }
        static var connect: String { t("Connect") }
    }

    enum Detail {
        static var gateway: String { t("Gateway") }
        static var latency: String { t("Latency") }
        static var channel: String { t("Channel") }
        static var history: String { t("Signal History") }
        static var time: String { t("Time") }
        static var notConnected: String { t("Not connected") }
    }

    enum WiFiOff {
        static var title: String { t("Wi-Fi is off") }
        static var hint: String { t("Turn Wi-Fi on in Control Center or Settings.") }
    }

    enum Notification {
        static var disconnectedTitle: String { t("Wi-Fi Disconnected") }
        static var disconnectedMessage: String { t("You are no longer connected.") }
        static var weakTitle: String { t("Weak Signal") }
    }

    enum Row {
        static var unknownBand: String { t("Unknown") }
    }

    enum Location {
        static var hint: String { t("Location access is needed to show Wi-Fi network names.") }
        static var allow: String { t("Allow Location Access") }
        static var openSettings: String { t("Open Privacy Settings ...") }
    }

    enum Adapters {
        static var ethernet: String { t("Ethernet") }
        static var thunderbolt: String { t("Thunderbolt") }
        static var other: String { t("Other Adapters") }
    }

    enum App {
        static var quit: String { t("Quit Adapterd") }
    }
}

private enum translations {
    static let en: [String: String] = [
        "Adapter": "Adapter",
        "Wi-Fi": "Wi-Fi",
        "Ethernet": "Ethernet",
        "Known Networks": "Known Networks",
        "Networks": "Networks",
        "Personal Hotspot": "Personal Hotspot",
        "Wi-Fi Settings ...": "Wi-Fi Settings …",
        "Password": "Password",
        "Cancel": "Cancel",
        "Connect": "Connect",
        "Gateway": "Gateway",
        "Latency": "Latency",
        "Channel": "Channel",
        "Signal History": "Signal History",
        "Time": "Time",
        "Not connected": "Not connected",
        "Wi-Fi is off": "Wi-Fi is off",
        "Turn Wi-Fi on in Control Center or Settings.": "Turn Wi-Fi on in Control Center or Settings.",
        "Thunderbolt": "Thunderbolt",
        "Other Adapters": "Other Adapters",
        "Wi-Fi Disconnected": "Wi-Fi Disconnected",
        "You are no longer connected.": "You are no longer connected.",
        "Weak Signal": "Weak Signal",
        "Unknown": "Unknown",
        "Location access is needed to show Wi-Fi network names.": "Location access is needed to show Wi-Fi network names.",
        "Allow Location Access": "Allow Location Access",
        "Open Privacy Settings ...": "Open Privacy Settings …",
        "Quit Adapterd": "Quit Adapterd",
    ]

    static let de: [String: String] = [
        "Adapter": "Verbindung",
        "Wi-Fi": "WLAN",
        "Ethernet": "Ethernet",
        "Known Networks": "Bekannte Netzwerke",
        "Networks": "Netzwerke",
        "Personal Hotspot": "Persönlicher Hotspot",
        "Wi-Fi Settings ...": "WLAN-Einstellungen …",
        "Password": "Passwort",
        "Cancel": "Abbrechen",
        "Connect": "Verbinden",
        "Gateway": "Gateway",
        "Latency": "Latenz",
        "Channel": "Kanal",
        "Signal History": "Signalverlauf",
        "Time": "Zeit",
        "Not connected": "Nicht verbunden",
        "Wi-Fi is off": "WLAN ist aus",
        "Turn Wi-Fi on in Control Center or Settings.": "Schalte WLAN im Kontrollzentrum oder in den Einstellungen ein.",
        "Thunderbolt": "Thunderbolt",
        "Other Adapters": "Andere Adapter",
        "Wi-Fi Disconnected": "WLAN getrennt",
        "You are no longer connected.": "Die Verbindung ist unterbrochen.",
        "Weak Signal": "Schwaches Signal",
        "Unknown": "Unbekannt",
        "Location access is needed to show Wi-Fi network names.": "Für WLAN-Namen wird der Zugriff auf den Standort benötigt.",
        "Allow Location Access": "Standortzugriff erlauben",
        "Open Privacy Settings ...": "Datenschutz-Einstellungen öffnen …",
        "Quit Adapterd": "Adapterd beenden",
    ]
}
