// Copied into every app that updates itself with Sparkle. The original is Sparkle/UpdateSupport.swift; change it
// there and copy it out again.
import AppKit
#if canImport(Sparkle)
import Sparkle

/// Keeps an app current and adds "Check for Updates…" to its menu. Updates download in the background and install
/// when the app quits, or sooner once the app is in the background with nothing unsaved. An app updated while in the
/// background reopens in the background, so it never takes focus from what you're doing.
@MainActor
final class AppUpdates: NSObject, SPUUpdaterDelegate {
    private static let shared = AppUpdates()
    private static let relaunchKey = "AppUpdatesRelaunch"
    /// True when this launch is the app reopening after a background update, so it shouldn't open windows.
    private(set) static var relaunchedInBackground = false
    private var hasUnsavedWork: @MainActor () -> Bool = { false }
    private var installNow: (() -> Void)?
    private lazy var controller = SPUStandardUpdaterController(
        startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)

    /// `hasUnsavedWork` should be true while quitting would lose something or interrupt a job.
    static func start(hasUnsavedWork: @escaping @MainActor () -> Bool) {
        shared.hasUnsavedWork = hasUnsavedWork
        shared.restoreBackgroundState()
        shared.controller.startUpdater()
        NotificationCenter.default.addObserver(
            shared, selector: #selector(installIfIdle),
            name: NSApplication.didResignActiveNotification, object: nil)
    }

    static func menuItem() -> NSMenuItem {
        let item = NSMenuItem(
            title: "Check for Updates…",
            action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)), keyEquivalent: "")
        item.target = shared.controller
        return item
    }

    static func checkForUpdates() { shared.controller.checkForUpdates(nil) }

    nonisolated func updater(
        _ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
        immediateInstallationBlock: @escaping () -> Void
    ) -> Bool {
        MainActor.assumeIsolated {
            installNow = immediateInstallationBlock
            installIfIdle()
        }
        return true
    }

    @objc private func installIfIdle() {
        guard let installNow, !NSApp.isActive, !hasUnsavedWork() else { return }
        self.installNow = nil
        UserDefaults.standard.set(
            ["hidden": NSApp.isHidden,
             "front": NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""],
            forKey: Self.relaunchKey)
        installNow()
    }

    /// After a background update, gives focus back to whatever had it, and hides the app again if it was hidden.
    private func restoreBackgroundState() {
        guard let state = UserDefaults.standard.dictionary(forKey: Self.relaunchKey) else { return }
        UserDefaults.standard.removeObject(forKey: Self.relaunchKey)
        Self.relaunchedInBackground = true
        let front = state["front"] as? String ?? ""
        let hidden = state["hidden"] as? Bool ?? false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if hidden { NSApp.hide(nil) }
            guard let other = NSRunningApplication.runningApplications(withBundleIdentifier: front).first else { return }
            if #available(macOS 14, *) { NSApp.yieldActivation(to: other) }
            other.activate(options: [])
        }
    }
}
#else
/// Built without Sparkle (on a Mac without the Sparkle folder, such as a shared office Mac): updates are off, and
/// the app updates however it was installed.
@MainActor
enum AppUpdates {
    static let relaunchedInBackground = false
    static func start(hasUnsavedWork: @escaping @MainActor () -> Bool) {}
    static func menuItem() -> NSMenuItem {
        let item = NSMenuItem()
        item.isHidden = true
        return item
    }
    static func checkForUpdates() {}
}
#endif
