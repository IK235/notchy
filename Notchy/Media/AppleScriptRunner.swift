import Foundation

enum AppleScriptRunner {
    struct ScriptError: Error {
        let code: Int
        let message: String
    }

    @discardableResult
    static func run(_ source: String) -> Result<String, ScriptError> {
        let nsResult = runWithNSAppleScript(source)
        if case .success(let value) = nsResult {
            return .success(value)
        }
        if let value = runWithOSAScriptProcess(source) {
            return .success(value)
        }
        if case .failure(let error) = nsResult {
            return .failure(error)
        }
        return .failure(ScriptError(code: -1, message: "AppleScript misslyckades"))
    }

    private static func runWithNSAppleScript(_ source: String) -> Result<String, ScriptError> {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else {
            return .failure(ScriptError(code: -1, message: "Kunde inte skapa script"))
        }
        let output = script.executeAndReturnError(&error)
        if let error {
            let message = error[NSAppleScript.errorMessage] as? String ?? "Okänt fel"
            let code = error[NSAppleScript.errorNumber] as? Int ?? -1
            MediaDebugLog.write("AppleScript error \(code): \(message)")
            return .failure(ScriptError(code: code, message: message))
        }
        guard let value = normalized(output.stringValue) else {
            return .failure(ScriptError(code: -1, message: "Tomt svar"))
        }
        return .success(value)
    }

    private static func runWithOSAScriptProcess(_ source: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", source]

        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr

        do {
            try process.run()
        } catch {
            return nil
        }
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let errData = stderr.fileHandleForReading.readDataToEndOfFile()
            if let err = String(data: errData, encoding: .utf8), !err.isEmpty {
                MediaDebugLog.write("osascript stderr: \(err)")
            }
            return nil
        }

        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        return normalized(String(data: data, encoding: .utf8))
    }

    private static func normalized(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        return value
    }
}

enum MediaDebugLog {
    private static let url = URL(fileURLWithPath: "/tmp/notchy-media.log")

    static func write(_ message: String) {
        let line = "\(ISO8601DateFormatter().string(from: Date())) \(message)\n"
        guard let data = line.data(using: .utf8) else { return }
        if FileManager.default.fileExists(atPath: url.path),
           let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }

    static func reset() {
        try? "".write(to: url, atomically: true, encoding: .utf8)
    }
}
