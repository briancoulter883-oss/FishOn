//
//  FishOnApp.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import SwiftUI
import SwiftData

@main
struct FishOnApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: CatchRecord.self)
    }
}
