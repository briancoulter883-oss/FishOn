//
//  FishOnApp.swift
//  FishOn
//

import SwiftUI
import SwiftData
import AppIntents

@main
struct FishOnApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [CatchRecord.self, Trip.self, RitualEvent.self])
    }
}

// MARK: - Siri / App Shortcuts

struct OpenFishOnIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Fish On"
    static var openAppWhenRun = true
    func perform() async throws -> some IntentResult { .result() }
}

struct FishOnShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenFishOnIntent(),
            phrases: [
                "\(.applicationName)",
                "Fish on with \(.applicationName)",
                "Log a fish with \(.applicationName)"
            ],
            shortTitle: "Open Fish On",
            systemImageName: "fish.fill"
        )
    }
}
