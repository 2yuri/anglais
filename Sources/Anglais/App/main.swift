import AppKit

if CommandLine.arguments.contains("--set-key") {
    // Reads the key from stdin, so it never shows up in the process list or shell history.
    let key = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
    let saved = key.hasPrefix("sk-") && KeyStore.save(key)
    print(saved ? "Key saved." : "Could not save the key. It should start with sk-.")
    exit(saved ? 0 : 1)
}

MainActor.assumeIsolated {
    #if DEBUG
    if let folder = ProcessInfo.processInfo.environment["ANGLAIS_SNAPSHOTS"] {
        Snapshots.write(to: URL(fileURLWithPath: folder))
        exit(0)
    }
    #endif
    let delegate = AppDelegate()
    NSApplication.shared.delegate = delegate
    NSApplication.shared.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { NSApplication.shared.run() }
}
