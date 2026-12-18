// SPDX-License-Identifier: GPL-3.0-only
import CryptoKit
import Foundation

func saveFiles(_ user: URL) throws -> [String] {
    let ignored = ["temp", "cache", "caches", "logs", "crashes", "crashdumps", "webcache",
                   "gpucache", "shadercache", "microsoft", "d3dscache", "code cache"]
    let folders = ["saved games", "saves", "save", "savegames", "savedata", "save data"]
    var saves: [String] = []
    func scan(_ path: String, includeAll: Bool, root: Bool = false) throws {
        let dir = user.appendingPathComponent(path)
        let names = try fm.contentsOfDirectory(atPath: dir.path)
        let cloud = !root && names.contains("steam_autocloud.vdf")
        for name in names where !name.hasPrefix(".") && !name.contains("\n") && !name.contains("\r") {
            let file = dir.appendingPathComponent(name)
            if file.linked { continue }
            let kind = try file.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey])
            let relative = path + "/" + name
            let lower = name.lowercased()
            if kind.isDirectory == true {
                if !ignored.contains(lower) {
                    try scan(relative, includeAll: includeAll || cloud || folders.contains(lower))
                }
            } else if kind.isRegularFile == true, includeAll || cloud ||
                        lower.contains(/\.(sav|save|sl2|rpgsave|ess|fos)$/) ||
                        lower.contains(/^(save|slot|autosave|quicksave|progress)/) {
                saves.append(relative)
            }
        }
    }
    for path in ["Saved Games", "Documents", "AppData/Roaming", "AppData/Local", "AppData/LocalLow"] {
        if let dir = try? user.local(path), dir.exists {
            try scan(path, includeAll: path == "Saved Games", root: true)
        }
    }
    return saves.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
}

func backup(_ user: URL, to folder: URL) throws {
    let names = try saveFiles(user)
    guard !names.isEmpty else { return }
    try folder.createDirectory()
    let old = try fm.contentsOfDirectory(atPath: folder.path).filter {
        $0.wholeMatch(of: /[0-9]{19}-[a-f0-9]{64}\.zip/) != nil
    }.sorted()
    let stage = folder.appendingPathComponent(UUID().uuidString)
    try stage.createDirectory()
    defer { try? fm.removeItem(at: stage) }
    var hash = SHA256()
    for name in names {
        let copy = stage.appendingPathComponent(name)
        try copy.deletingLastPathComponent().createDirectory()
        try fm.copyItem(at: user.local(name), to: copy)
        hash.update(data: Data((name + "\0").utf8))
        hash.update(data: Data(try copy.checksum()))
    }
    let suffix = "-\(hash.finalize().hex).zip"
    if let last = old.last, last.hasSuffix(suffix), let zip = try? folder.local(last),
       (try? run("unzip", ["-tqq", zip.path])) != nil { return }
    let list = stage.appendingPathComponent("files")
    try Data((names.joined(separator: "\n") + "\n").utf8).write(to: list)
    let input = try FileHandle(forReadingFrom: list)
    defer { try? input.close() }
    let zip = stage.appendingPathComponent("saves.zip")
    try run("zip", ["-1qX", zip.path, "-@"], in: stage, input: input)
    try run("unzip", ["-tqq", zip.path])
    let stamp = Int64(Date().timeIntervalSince1970 * 1e9)
    try fm.moveItem(at: zip, to: folder.appendingPathComponent("\(stamp)" + suffix))
    for name in old.dropLast(2) {
        let path = try folder.local(name)
        if try path.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true {
            try fm.removeItem(at: path)
        }
    }
    print("[Toolkit] Backed up \(names.count) save files")
}

func copyCache(_ source: URL, to target: URL, restore: Bool) throws {
    guard source.exists, !source.linked, !target.linked else { return }
    try target.createDirectory()
    let stage = target.appendingPathComponent(UUID().uuidString)
    try stage.createDirectory()
    defer { try? fm.removeItem(at: stage) }
    for name in try fm.contentsOfDirectory(atPath: source.path) {
        let metal = name == "com.apple.metal"
        guard metal || (name.hasPrefix("shaders_") && name.hasSuffix(".db")),
              let src = try? source.local(name), let dest = try? target.local(name) else { continue }
        let temp = stage.appendingPathComponent(name)
        if metal {
            guard !(restore && dest.exists), let files = fm.enumerator(at: src, includingPropertiesForKeys: nil),
                  !files.contains(where: { ($0 as? URL)?.linked != false }) else { continue }
            try fm.copyItem(at: src, to: temp)
        } else {
            if restore, try fm.contentsOfDirectory(atPath: target.path).contains(where: { $0.hasPrefix(name) }) { continue }
            let wal = src.path + "-wal"
            guard !fm.fileExists(atPath: wal) || (try? fm.attributesOfItem(atPath: wal)[.size] as? Int) == 0,
                  try src.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else { continue }
            try fm.copyItem(at: src, to: temp)
            guard (try? run("sqlite3", ["-init", "/dev/null", "-readonly", temp.path, "PRAGMA quick_check;"])) == "ok" else { continue }
        }
        if restore || !dest.exists {
            try fm.moveItem(at: temp, to: dest)
        } else {
            _ = try fm.replaceItemAt(dest, withItemAt: temp)
        }
        print("[Toolkit] \(restore ? "Restored" : "Saved") \(name)")
    }
}

func hook(_ args: [String], environment env: [String: String], support: URL, cache: URL) throws {
    guard let app = env["SteamAppId"] ?? env["STEAM_COMPAT_APP_ID"],
          app.wholeMatch(of: /[1-9][0-9]*/) != nil, args.count >= 3 else { return }
    let root = try support.local("notproton/alloy")
    switch URL(fileURLWithPath: args[0]).lastPathComponent {
    case "backup":
        guard let path = env["STEAM_COMPAT_DATA_PATH"], path.hasPrefix("/"),
              URL(fileURLWithPath: path).lastPathComponent == app else { return }
        let user = try URL(fileURLWithPath: path).local("pfx/drive_c/users/steamuser")
        try backup(user, to: root.local("Backups/\(app)"))
    case "cache":
        let exe = args[args.count - 1].replacingOccurrences(of: "\\", with: "/").components(separatedBy: "/").last ?? ""
        guard exe.lowercased().wholeMatch(of: /[^\/:]+\.exe/) != nil else { return }
        let live = try cache.local("dxmt/\(exe)")
        let saved = try root.local("Shaders/\(app)/\(exe)")
        if args[1] == "prelaunch" { try copyCache(saved, to: live, restore: true) }
        if args[1] == "postexit", args[2] == "0" { try copyCache(live, to: saved, restore: false) }
    default: return
    }
}
