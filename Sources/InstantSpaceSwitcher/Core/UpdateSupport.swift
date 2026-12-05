// Copied into every app App Updater manages. The original is Updater/UpdateSupport.swift; change it there
// and copy it out again.
import AppKit

/// Adds "Check for Updates…" to an app, and lets App Updater close the app when an update is ready.
@MainActor
final class AppUpdates: NSObject {
    private static let shared = AppUpdates()
    private var hasUnsavedWork: @MainActor () -> Bool = { false }

    /// `hasUnsavedWork` should be true while quitting would lose something or interrupt a job.
    static func start(hasUnsavedWork: @escaping @MainActor () -> Bool) {
        shared.hasUnsavedWork = hasUnsavedWork
        DistributedNotificationCenter.default().addObserver(
            shared, selector: #selector(quitRequested),
            name: Notification.Name("com.jackbrannen.appupdater.quit-if-idle"),
            object: Bundle.main.bundleIdentifier, suspensionBehavior: .deliverImmediately)
    }

    static func menuItem() -> NSMenuItem {
        let item = NSMenuItem(title: "Check for Updates…", action: #selector(check), keyEquivalent: "")
        item.target = shared
        return item
    }

    static func checkForUpdates() {
        NSWorkspace.shared.open(URL(string: "appupdater://check")!)
    }

    @objc private func check() { Self.checkForUpdates() }

    /// Staying open is the answer "not now": App Updater sees the app still running and asks instead.
    @objc private func quitRequested() {
        if !hasUnsavedWork() { NSApp.terminate(nil) }
    }
}
