// SPDX-License-Identifier: GPL-3.0-only
import Foundation

@main
struct Smoke {
    static func main() throws {
        let contents = URL(fileURLWithPath: CommandLine.arguments[1])
        let support = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try support.createDirectory()
        defer { try? fm.removeItem(at: support) }
        let core = contents.appendingPathComponent("Frameworks/Toolkit.dylib")
        let installation = Installation(support: support, contents: contents, core: core)
        let np = installation.np
        func put(_ file: URL, _ data: Data) throws {
            try file.deletingLastPathComponent().createDirectory()
            try data.write(to: file)
        }
        func expectFailure(_ action: () throws -> Void) {
            do { try action(); fatalError("Expected failure") } catch {}
        }

        expectFailure { try installation.apply(remove: false) }
        let dll = "x86_64-windows/d3d11.dll"
        let engine = support.appendingPathComponent("Alloy/Runtimes/alloy-dxmt-dx12-3.0.2-cx26.3-4/wine/lib/wine")
        try put(np.appendingPathComponent("runners/crossover-26.3.0.39832/CrossOver/lib/dxmt/" + dll), Data())
        try put(engine.appendingPathComponent(dll), Data(count: 64) + Data("Wine builtin DLL".utf8))
        try put(engine.appendingPathComponent("x86_64-unix/winemetal.so"), Data(contentsOf: core))
        try installation.apply(remove: false)
        let variant = np.appendingPathComponent("variants/alloy-toolkit.conf")
        let old = try String(contentsOf: variant, encoding: .utf8)
        precondition(old.contains("graphics/alloy-toolkit-3.0.2\n"))
        let latest = support.appendingPathComponent("Alloy/Runtimes/alloy-dxmt-dx12-3.1.1-cx26.3-1/wine/lib/wine")
        try put(latest.appendingPathComponent(dll), Data(contentsOf: engine.appendingPathComponent(dll)))
        try installation.apply(remove: false)
        let fallback = try String(contentsOf: variant, encoding: .utf8)
        precondition(fallback == old)
        try put(latest.appendingPathComponent("x86_64-unix/winemetal.so"), Data(contentsOf: core))
        try installation.apply(remove: false)
        let updated = try String(contentsOf: variant, encoding: .utf8)
        precondition(updated.contains("Alloy DXMT 3.1.1\n") && updated.contains("graphics/alloy-toolkit-3.1.1-cx26.3-1\n"))
        let script = np.appendingPathComponent("alloy/hooks.py")
        try put(script, Data("old".utf8))
        var hashes = try installation.check()
        hashes["alloy/hooks.py"] = try script.checksum().hex
        try put(np.appendingPathComponent(installation.manifest), PropertyListEncoder().encode(hashes))
        try installation.apply(remove: false)
        precondition(!script.exists && np.appendingPathComponent("alloy/Previous/alloy/hooks.py").exists)
        for name in ["backup", "cache", "Toolkit.dylib"] {
            let path = np.appendingPathComponent("alloy/\(name)").path
            precondition(fm.isExecutableFile(atPath: path))
            try run("codesign", ["--verify", "--strict", path])
        }

        let prefix = support.appendingPathComponent("123")
        let user = prefix.appendingPathComponent("pfx/drive_c/users/steamuser")
        let env = ["SteamAppId": "123", "STEAM_COMPAT_DATA_PATH": prefix.path]
        let slot = "AppData/Local/Title/Saved/SaveGames/Profile 1.dat"
        try put(user.appendingPathComponent("Documents/notes.txt"), Data())
        try fm.createSymbolicLink(at: user.appendingPathComponent("Documents/outside"), withDestinationURL: support)
        try fm.createSymbolicLink(at: user.appendingPathComponent("Documents/slot.sav"), withDestinationURL: core)
        expectFailure { _ = try user.local("Documents/outside") }
        for value in ["a", "b", "c", "d", "d"] {
            try put(user.appendingPathComponent(slot), Data(value.utf8))
            try hook(["backup", "prelaunch", "Game.exe"], environment: env, support: support, cache: support)
        }
        let saves = try saveFiles(user)
        precondition(saves == [slot])
        let backups = np.appendingPathComponent("alloy/Backups/123")
        let archives = try fm.contentsOfDirectory(atPath: backups.path).sorted()
        let values = try archives.map { try run("unzip", ["-p", backups.appendingPathComponent($0).path]) }
        precondition(values == ["b", "c", "d"])

        let live = support.appendingPathComponent("dxmt/A Game.exe")
        let db = live.appendingPathComponent("shaders_320.db")
        let metal = live.appendingPathComponent("com.apple.metal/pipeline")
        try put(metal, Data("old".utf8))
        try run("sqlite3", [db.path, "CREATE TABLE shaders(id INTEGER);"])
        for status in ["1", "0", "0"] {
            try hook(["cache", "postexit", status, "S:\\Title\\A Game.exe"],
                     environment: env, support: support, cache: support)
            precondition(np.appendingPathComponent("alloy/Shaders/123/A Game.exe/shaders_320.db").exists == (status == "0"))
        }
        try fm.removeItem(at: db)
        try put(metal, Data("live".utf8))
        try hook(["cache", "prelaunch", "/Title/A Game.exe"], environment: env, support: support, cache: support)
        let pipeline = try Data(contentsOf: metal)
        precondition(db.exists && pipeline == Data("live".utf8))

        let plugin = np.appendingPathComponent("plugins/alloy-toolkit.conf")
        let original = try Data(contentsOf: plugin)
        try put(plugin, Data())
        expectFailure { try installation.apply(remove: true) }
        expectFailure { try installation.apply(remove: false) }
        try put(plugin, original)
        try installation.apply(remove: true)
        precondition(!plugin.exists && !installation.installed && backups.exists)
        print("Installation, migration, backups, cache recovery and removal passed.")
    }
}
