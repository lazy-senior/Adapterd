//
//  PanelVisibilityObserver.swift
//  Adapterd
//

import SwiftUI
import AppKit

/// Reports when the window hosting this view (the `MenuBarExtra` panel) becomes
/// visible or hidden. The panel's window is reused between openings, so
/// `onAppear`/`onDisappear` are not reliable for this.
struct PanelVisibilityObserver: NSViewRepresentable {
    let onChange: (Bool) -> Void

    func makeNSView(context: Context) -> ObserverView {
        let view = ObserverView()
        view.onChange = onChange
        return view
    }

    func updateNSView(_ view: ObserverView, context: Context) {
        view.onChange = onChange
    }

    final class ObserverView: NSView {
        var onChange: ((Bool) -> Void)?
        private var observers: [NSObjectProtocol] = []

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            removeObservers()

            guard let window else {
                onChange?(false)
                return
            }

            let center = NotificationCenter.default
            let report: (Notification) -> Void = { [weak self, weak window] _ in
                guard let window else { return }
                MainActor.assumeIsolated {
                    self?.onChange?(window.isVisible && window.occlusionState.contains(.visible))
                }
            }
            for name in [
                NSWindow.didChangeOcclusionStateNotification,
                NSWindow.didBecomeKeyNotification,
                NSWindow.didResignKeyNotification,
            ] {
                observers.append(center.addObserver(forName: name, object: window, queue: .main, using: report))
            }

            onChange?(window.isVisible && window.occlusionState.contains(.visible))
        }

        private func removeObservers() {
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
        }

        deinit {
            observers.forEach(NotificationCenter.default.removeObserver)
        }
    }
}
