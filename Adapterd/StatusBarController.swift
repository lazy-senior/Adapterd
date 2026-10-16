//
//  StatusBarItem.swift
//  Adapterd
//

import SwiftUI
import AppKit
import Combine

@MainActor
final class StatusBarController: ObservableObject {
    static let shared = StatusBarController()

    private var statusItem: NSStatusItem?
    private var panel: NSPanel?
    private var hostView: NSHostingView<MenuBarContentView>?
    private var eventMonitor: Any?

    let monitor = NetworkMonitor()

    private init() {}

    func run() {
        let item = NSStatusBar.system.statusItem(withLength: 30)
        item.button?.image = NSImage(systemSymbolName: "wifi", accessibilityDescription: "Wi-Fi")
        item.button?.imageScaling = .scaleProportionallyUpOrDown
        item.button?.target = self
        item.button?.action = #selector(StatusBarController.toggle(_:))
        statusItem = item
        updateIcon()

        monitor.$wifiDetail.sink { [weak self] _ in self?.updateIcon() }.store(in: &cancellables)
        monitor.$isWiFiEnabled.sink { [weak self] _ in self?.updateIcon() }.store(in: &cancellables)

        NotificationService.requestAuthorization()
        Task { await monitor.start() }
    }

    @objc func toggle(_ sender: AnyObject) {
        if let panel, panel.isVisible {
            closePanel()
        } else {
            showPanel()
        }
    }

    func updateIcon() {
        let detail = monitor.wifiDetail
        let bars = detail?.bars ?? 0
        let name: String
        if detail == nil {
            name = "wifi.slash"
        } else if bars > 0.33 {
            name = "wifi"
        } else {
            name = "wifi.exclamationmark"
        }
        statusItem?.button?.image = NSImage(systemSymbolName: name, accessibilityDescription: "Wi-Fi")
        statusItem?.button?.title = detail?.ssid ?? ""
    }

    private func showPanel() {
        let content = MenuBarContentView(monitor: monitor)
        let host = NSHostingView(rootView: content)

        let newPanel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 520),
            styleMask: [.nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        newPanel.level = .floating
        newPanel.isFloatingPanel = true
        newPanel.isOpaque = false
        newPanel.backgroundColor = NSColor.clear
        newPanel.hasShadow = true
        newPanel.contentView = host

        position(newPanel)
        installEscapeClose()
        newPanel.orderFront(nil)

        panel = newPanel
        hostView = host
    }

    private func closePanel() {
        eventMonitor = nil
        panel?.orderOut(nil)
        panel = nil
        hostView = nil
    }

    private func position(_ panel: NSPanel) {
        guard let button = statusItem?.button else { return }
        let buttonScreen = button.convert(button.bounds, to: nil)
        let screenFrame = NSScreen.main?.frame ?? .zero
        let width: CGFloat = 360
        let height: CGFloat = 520
        let x = buttonScreen.midX - width / 2
        let y = screenFrame.maxY - buttonScreen.maxY - height - 4
        let rect = NSRect(x: x, y: max(40, y), width: width, height: height)
        panel.setFrame(rect, display: true)
        hostView?.frame = rect
    }

    private func installEscapeClose() {
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 {
                self?.closePanel()
            }
        }
    }

    private var cancellables: Set<AnyCancellable> = []
}
