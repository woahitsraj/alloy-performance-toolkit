// SPDX-License-Identifier: GPL-3.0-only
import Foundation

@main
struct Hook {
    static func main() {
        umask(0o077)
        do {
            let cache = try run("getconf", ["DARWIN_USER_CACHE_DIR"])
            guard cache.hasPrefix("/") else { throw Failure("Missing system cache location.") }
            try hook(CommandLine.arguments, environment: ProcessInfo.processInfo.environment,
                     support: URL.applicationSupportDirectory, cache: URL(fileURLWithPath: cache))
        } catch {
            print("[Toolkit] \(error.localizedDescription)")
        }
    }
}
