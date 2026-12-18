// SPDX-License-Identifier: GPL-3.0-only
import AppKit

@main @MainActor
struct Installer {
    static let bundle = Bundle.main
    static let version = bundle.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    static let installation = Installation(
        support: .applicationSupportDirectory,
        contents: bundle.bundleURL.appendingPathComponent("Contents"),
        core: URL(fileURLWithPath: "/Applications/Alloy.app/Contents/Frameworks/libAlloyFrameGenCore.dylib")
    )

    static func alert(_ title: String, _ text: String, _ buttons: [String]) -> NSApplication.ModalResponse {
        let panel = NSAlert()
        panel.messageText = title
        panel.informativeText = text
        for button in buttons { panel.addButton(withTitle: button) }
        return panel.runModal()
    }

    static func main() {
        umask(0o077)
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        app.finishLaunching()
        app.activate(ignoringOtherApps: true)
        let installed = installation.installed
        let choice = alert("Alloy Performance Toolkit \(version)",
            "Add frame generation, input latency controls, shader caching and save backups to Steam for all compatible games.\n\nRequires NotProton with CrossOver 26.3 Rosetta and Alloy 3.0.2. Your games and saves stay in place.",
            installed ? ["Update", "Uninstall…", "Cancel"] : ["Install", "Cancel"])
        let remove = installed && choice == .alertSecondButtonReturn
        guard choice == .alertFirstButtonReturn || remove else { return }
        if remove {
            guard alert("Remove the toolkit?",
                "Switch games back to a standard graphics backend first. Save archives, shader copies and the graphics snapshot will stay on this Mac.",
                ["Cancel", "Uninstall"]) == .alertSecondButtonReturn else { return }
        }
        while !NSRunningApplication.runningApplications(withBundleIdentifier: "com.valvesoftware.steam").isEmpty {
            guard alert("Quit Steam to continue",
                "Close your games and let Steam Cloud finish syncing. Choose Steam → Quit Steam, then try again.",
                ["Try Again", "Cancel"]) == .alertFirstButtonReturn else { return }
        }
        do {
            try installation.apply(remove: remove)
            let title = remove ? "Toolkit removed" : "Toolkit \(installed ? "updated" : "installed")"
            let detail = remove ? "Reopen Steam to refresh your Compatibility settings." :
                "In Steam, right-click a game and open Properties → Compatibility. Choose NotProton 26.3 (Rosetta), then Alloy DXMT 3.0.2 under Graphics.\n\nFeatures start off for new games. Reopen this app to update or uninstall."
            if alert(title, detail, ["Done", "Open Steam"]) == .alertSecondButtonReturn,
               let steam = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.valvesoftware.steam") {
                NSWorkspace.shared.open(steam)
            }
        } catch {
            if alert("Couldn’t \(remove ? "remove" : "install") the toolkit", error.localizedDescription,
                     ["Close", "Setup Guide"]) == .alertSecondButtonReturn {
                NSWorkspace.shared.open(URL(string: "https://github.com/woahitsraj/alloy-performance-toolkit#install")!)
            }
        }
    }
}
