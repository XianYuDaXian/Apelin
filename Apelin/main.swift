import Darwin
import UIKit

// Keep kwwk request bodies uncompressed; some custom relays reject gzip.
setenv("KWWK_GZIP_REQUEST_BODIES", "0", 1)

// Clear saved scene state on cold launch before UIApplicationMain reads it; skipped on Mac Catalyst.
#if !targetEnvironment(macCatalyst)
    do {
        if let bundleIdentifier = Bundle.main.bundleIdentifier {
            let library = try FileManager.default.url(for: .libraryDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
            try SceneRestorationReset.removeSavedState(in: library, bundleIdentifier: bundleIdentifier)
        }
    } catch {
        NSLog("Could not clear saved scene state: %@", String(describing: error))
    }
#endif

UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(AppDelegate.self))
