import Darwin
import Foundation

// Same wire policy as the app and workers, for any in-process network client.
setenv("KWWK_GZIP_REQUEST_BODIES", "0", 1)

private let executableSuffix = "/usr/libexec/apelind"

// Derive install root from own executable path; refuse unrecognised locations.
guard let ownPath = executablePath(pid: getpid()), ownPath.hasSuffix(executableSuffix) else {
    NSLog("apelind: refusing to start from an unrecognised path")
    exit(EX_CONFIG)
}

private let root = String(ownPath.dropLast(executableSuffix.count))
private let installRoot = root.isEmpty ? "/" : root

if CommandLine.arguments.dropFirst().first == SessionLink.sessionArgument {
    SessionHost(installRoot: installRoot, ownPath: ownPath).run()
} else {
    Proxy(installRoot: installRoot, ownExecutable: ownPath).run()
}
