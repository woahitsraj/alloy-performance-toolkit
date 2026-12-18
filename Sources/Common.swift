// SPDX-License-Identifier: GPL-3.0-only
import CryptoKit
import Foundation

var fm: FileManager { .default }

struct Failure: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

extension URL {
    var exists: Bool { fm.fileExists(atPath: path) }
    var linked: Bool { (try? fm.destinationOfSymbolicLink(atPath: path)) != nil }

    func local(_ relative: String) throws -> URL {
        guard !relative.hasPrefix("/"), !relative.isEmpty else { throw Failure("Expected a relative path.") }
        var url = self
        for part in relative.split(separator: "/") {
            guard part != "..", part != "." else { throw Failure("Invalid path.") }
            url.appendPathComponent(String(part))
            if url.linked { throw Failure("Skipped a symbolic link at \(url.path).") }
        }
        return url
    }

    func createDirectory() throws {
        try fm.createDirectory(at: self, withIntermediateDirectories: true)
    }

    func checksum() throws -> SHA256.Digest {
        let file = try FileHandle(forReadingFrom: self)
        defer { try? file.close() }
        var hash = SHA256()
        while let chunk = try file.read(upToCount: 1024 * 1024) { hash.update(data: chunk) }
        return hash.finalize()
    }
}

extension SHA256.Digest {
    var hex: String { map { String(format: "%02x", $0) }.joined() }
}

@discardableResult
func run(_ tool: String, _ arguments: [String], in directory: URL? = nil, input: FileHandle? = nil) throws -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/" + tool)
    process.arguments = arguments
    process.environment = ["PATH": "/usr/bin:/bin", "LANG": "en_US.UTF-8"]
    process.currentDirectoryURL = directory
    process.standardInput = input ?? FileHandle.nullDevice
    let output = Pipe()
    process.standardOutput = output
    try process.run()
    let bytes = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { throw Failure("\(tool) failed.") }
    return String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
}
