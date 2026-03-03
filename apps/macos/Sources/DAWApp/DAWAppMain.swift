import AppKit
import SwiftUI

extension Notification.Name {
    static let dawNewProject = Notification.Name("daw.command.newProject")
    static let dawOpenProject = Notification.Name("daw.command.openProject")
    static let dawSaveProject = Notification.Name("daw.command.saveProject")
    static let dawSaveProjectAs = Notification.Name("daw.command.saveProjectAs")
    static let dawDevReloadEngine = Notification.Name("daw.command.dev.reloadEngine")
    static let dawDevLoadDemoProject = Notification.Name("daw.command.dev.loadDemoProject")
    static let dawDevRefreshArrangement = Notification.Name("daw.command.dev.refreshArrangement")
    static let dawDevTickEngine = Notification.Name("daw.command.dev.tickEngine")
}

@main
struct DAWAppMain: App {
    @StateObject private var store = Store()
    @StateObject private var appSession = AppSession()

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        WindowGroup("DAW Launcher") {
            LauncherView()
                .environmentObject(appSession)
        }

        WindowGroup("DAW Studio", id: "studio") {
            ContentView()
                .environmentObject(store)
                .environmentObject(appSession)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Project") {
                    NotificationCenter.default.post(name: .dawNewProject, object: nil)
                }
                .keyboardShortcut("n", modifiers: .command)
            }

            CommandGroup(after: .saveItem) {
                Button("Open Project...") {
                    NotificationCenter.default.post(name: .dawOpenProject, object: nil)
                }
                .keyboardShortcut("o", modifiers: .command)

                Button("Save Project") {
                    NotificationCenter.default.post(name: .dawSaveProject, object: nil)
                }
                .keyboardShortcut("s", modifiers: .command)

                Button("Save Project As...") {
                    NotificationCenter.default.post(name: .dawSaveProjectAs, object: nil)
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            }

            CommandMenu("Dev") {
                Button("Reload Engine") {
                    NotificationCenter.default.post(name: .dawDevReloadEngine, object: nil)
                }
                Button("Load Demo Project") {
                    NotificationCenter.default.post(name: .dawDevLoadDemoProject, object: nil)
                }
                Button("Refresh Arrangement") {
                    NotificationCenter.default.post(name: .dawDevRefreshArrangement, object: nil)
                }
                Divider()
                Button("Tick Engine +128") {
                    NotificationCenter.default.post(name: .dawDevTickEngine, object: nil)
                }
            }
        }
    }
}
