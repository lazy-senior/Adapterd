//
//  AdapterdApp.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 18.05.26.
//

import SwiftUI
import SwiftData

@main
struct AdapterdApp: App {
    var body: some Scene {
//        WindowGroup {
//            ContentView()
//        }
//        .modelContainer(sharedModelContainer)
        MenuBarExtra("Adapterd", systemImage: "point.bottomleft.forward.to.arrow.triangle.uturn.scurvepath.fill") {
            MenuBarContentView()
        }
        .menuBarExtraStyle(.window)
    }
}
