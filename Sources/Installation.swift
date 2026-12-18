// SPDX-License-Identifier: GPL-3.0-only
import CryptoKit
import Foundation

struct Installation {
    let support: URL
    let contents: URL
    let core: URL
    var np: URL { support.appendingPathComponent("notproton") }
    let manifest = "alloy/install.plist"
    var installed: Bool { np.appendingPathComponent(manifest).exists }
    let payload = [
        "alloy/Toolkit.dylib": "Frameworks/Toolkit.dylib",
        "alloy/backup": "Helpers/Hook",
        "alloy/cache": "Helpers/Hook",
        "variants/alloy-toolkit.conf": "Resources/variant.conf",
        "plugins/alloy-toolkit.conf": "Resources/controls.conf"
    ]

    func check() throws -> [String: String] {
        let state = try np.local(manifest)
        guard state.exists else { return [:] }
        let hashes = try PropertyListDecoder().decode([String: String].self, from: Data(contentsOf: state))
        for (name, hash) in hashes {
            guard payload[name] != nil || ["alloy/hooks.py", "alloy/games.plist"].contains(name) ||
                  name.wholeMatch(of: /(plugins|variants)\/alloy-[a-z0-9-]+\.conf/) != nil,
                  let file = try? np.local(name), file.exists, try file.checksum().hex == hash else {
                throw Failure("The file \(name) is missing or has changed. Restore the original before continuing.")
            }
        }
        return hashes
    }

    func graphics() throws {
        let source = support.appendingPathComponent("Alloy/Runtimes/alloy-dxmt-dx12-3.0.2-cx26.3-4/wine/lib/wine")
        let base = np.appendingPathComponent("runners/crossover-26.3.0.39832/CrossOver/lib/dxmt")
        guard base.appendingPathComponent("x86_64-windows/d3d11.dll").exists else {
            throw Failure("In NotProton, install the CrossOver 26.3.0.39832 Rosetta runner first.")
        }
        guard core.exists, (try? run("codesign", ["--verify", core.path])) != nil else {
            throw Failure("Install Alloy 3.0.2 in Applications. Its frame generation library is missing or has an invalid signature.")
        }
        var names = ["x86_64-unix/winemetal.so"]
        for arch in ["x86_64-windows", "i386-windows"] {
            for dll in ["d3d10core", "d3d11", "dxgi", "winemetal", "nvapi64", "nvngx"] {
                let name = "\(arch)/\(dll).dll"
                if base.appendingPathComponent(name).exists { names.append(name) }
            }
        }
        var missing: [(URL, URL)] = []
        for name in names {
            let input = source.appendingPathComponent(name)
            guard input.exists else {
                throw Failure("Open Alloy 3.0.2 and choose Setup → Install Everything. The engine is missing \(name).")
            }
            if name.hasSuffix(".dll") {
                let file = try FileHandle(forReadingFrom: input)
                defer { try? file.close() }
                try file.seek(toOffset: 64)
                guard try file.read(upToCount: 16) == Data("Wine builtin DLL".utf8) else {
                    throw Failure("Incompatible Alloy graphics library \(name).")
                }
            }
            let output = try np.local("graphics/alloy-toolkit-3.0.2/\(name)")
            if output.exists {
                guard try input.checksum() == output.checksum() else {
                    throw Failure("The graphics file at \(output.path) differs from Alloy's copy. It was left in place.")
                }
            } else {
                missing.append((input, output))
            }
        }
        for (input, output) in missing {
            try output.deletingLastPathComponent().createDirectory()
            let temp = output.deletingLastPathComponent().appendingPathComponent(UUID().uuidString)
            defer { try? fm.removeItem(at: temp) }
            try fm.copyItem(at: input, to: temp)
            guard try input.checksum() == temp.checksum() else { throw Failure("Graphics copy failed verification.") }
            try fm.moveItem(at: temp, to: output)
        }
    }

    func apply(remove: Bool) throws {
        guard !np.linked else { throw Failure("NotProton’s data folder is a symbolic link.") }
        let previous = try check()
        let next = remove ? [:] : payload
        let names = Set(previous.keys).union(next.keys)
        var originals: [String: Data] = [:]
        for name in names.union([manifest]) {
            let file = try np.local(name)
            if file.exists {
                guard previous[name] != nil || name == manifest else {
                    throw Failure("An existing file at \(file.path) does not belong to this installation.")
                }
                originals[name] = try Data(contentsOf: file)
            }
        }
        let data = try next.mapValues { try Data(contentsOf: contents.appendingPathComponent($0)) }
        if !remove {
            try graphics()
            for name in previous.keys where next[name] == nil {
                let archive = try np.local("alloy/Previous/\(name)")
                try archive.deletingLastPathComponent().createDirectory()
                try originals[name]?.write(to: archive, options: .atomic)
            }
        }
        func write(_ name: String, _ bytes: Data?) throws {
            let file = try np.local(name)
            guard let bytes else {
                if file.exists { try fm.removeItem(at: file) }
                return
            }
            try file.deletingLastPathComponent().createDirectory()
            try bytes.write(to: file, options: .atomic)
            let mode = payload[name]?.hasPrefix("Helpers/") == true || name.hasSuffix(".dylib") ? 0o755 : 0o644
            try fm.setAttributes([.posixPermissions: mode], ofItemAtPath: file.path)
        }
        var changed: [String] = []
        do {
            for name in names {
                changed.append(name)
                try write(name, data[name])
            }
            let hashes = data.mapValues { SHA256.hash(data: $0).hex }
            changed.append(manifest)
            try write(manifest, remove ? nil : PropertyListEncoder().encode(hashes))
            _ = try check()
        } catch {
            for name in changed.reversed() { try? write(name, originals[name]) }
            throw error
        }
    }
}
