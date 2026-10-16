//
//  AdapterdApp.swift
//  Adapterd
//

import SwiftUI

@main
struct AdapterdApp: App {
    var body: some Scene {
        WindowGroup {
            EmptyView()
                .onAppear { StatusBarController.shared.run() }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultPosition(.trailing)
    }
}
