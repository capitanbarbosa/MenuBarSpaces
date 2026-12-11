import AppKit
import ApplicationServices
import Darwin
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItemController: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        ProcessInfo.processInfo.disableAutomaticTermination("menu bar extra")
        ProcessInfo.processInfo.disableSuddenTermination()
        NSApp.setActivationPolicy(.accessory)

        let myPID = ProcessInfo.processInfo.processIdentifier
        let bundleID = Bundle.main.bundleIdentifier ?? "com.wiz.ActiveMenuBar"
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
        where app.processIdentifier != myPID {
            app.forceTerminate()
        }

        // Saved "not visible" flags make extras flash an empty gap then vanish.
        let defaults = UserDefaults.standard
        for key in defaults.dictionaryRepresentation().keys
        where key.hasPrefix("NSStatusItem") {
            defaults.removeObject(forKey: key)
        }

        statusItemController = StatusItemController()
        adoptLoginItem()

        if !AXIsProcessTrusted() {
            print("ActiveMenuBar: Accessibility OFF for \(Bundle.main.bundlePath)")
            print("Enable that exact app in System Settings → Privacy & Security → Accessibility")
        } else {
            print("ActiveMenuBar: Accessibility ON")
        }
    }

    /// Finder / Spotlight open an already-running LSUIElement app without
    /// launching a new process. Restore the strip instead of appearing dead.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        statusItemController?.reveal()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        statusItemController = nil
    }

    /// Bind Open at Login to this running copy, and drop the old LaunchAgent
    /// that still pointed at ~/Applications/ActiveMenuBar.app.
    private func adoptLoginItem() {
        let label = "com.wiz.ActiveMenuBar"
        let uid = getuid()
        let plist = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(label).plist")
        let bootout = Process()
        bootout.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        bootout.arguments = ["bootout", "gui/\(uid)/\(label)"]
        bootout.standardOutput = FileHandle.nullDevice
        bootout.standardError = FileHandle.nullDevice
        try? bootout.run()
        bootout.waitUntilExit()
        try? FileManager.default.removeItem(at: plist)

        do {
            try SMAppService.mainApp.register()
        } catch {
            print("ActiveMenuBar: login item register failed \(error)")
        }
    }
}
