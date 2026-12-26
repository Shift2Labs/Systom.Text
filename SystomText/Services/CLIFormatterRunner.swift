import Foundation

/// Runs stdin→stdout CLI formatters with a short timeout.
enum CLIFormatterRunner {
    static let defaultTimeoutSeconds: TimeInterval = 8

    enum RunnerError: Error, Equatable, LocalizedError {
        case emptyCommand
        case timedOut
        case notFound(String)
        case commandFailed(status: Int32, stderr: String)
        case invalidOutput

        var errorDescription: String? {
            switch self {
            case .emptyCommand:
                return "Formatter command is empty"
            case .timedOut:
                return "Formatter timed out"
            case .notFound(let name):
                return "Formatter not found on PATH: \(name)"
            case .commandFailed(_, let stderr):
                if stderr.isEmpty {
                    return "Formatter failed"
                }
                return stderr
            case .invalidOutput:
                return "Formatter produced no output"
            }
        }
    }

    static func format(
        _ text: String,
        using formatter: CLIFormatter,
        fileName: String = "stdin.txt",
        timeout: TimeInterval = defaultTimeoutSeconds
    ) throws -> String {
        guard formatter.kind == .command else {
            throw RunnerError.emptyCommand
        }
        let trimmed = formatter.command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw RunnerError.emptyCommand }

        let shellCommand = formatter.resolvedCommand(for: fileName)
        return try execute(shellCommand: shellCommand, stdin: text, timeout: timeout)
    }

    /// Returns true when `executable` resolves on PATH.
    static func isExecutableOnPATH(_ executable: String) -> Bool {
        let name = (executable as NSString).lastPathComponent
        guard !name.isEmpty else { return false }
        if name.contains("/") {
            return FileManager.default.isExecutableFile(atPath: name)
        }
        let path = ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin:/usr/local/bin"
        for dir in path.split(separator: ":") {
            let candidate = URL(fileURLWithPath: String(dir)).appendingPathComponent(name).path
            if FileManager.default.isExecutableFile(atPath: candidate) {
                return true
            }
        }
        // Common Apple Silicon Homebrew path even if PATH is minimal (GUI apps).
        let extras = [
            "/opt/homebrew/bin/\(name)",
            "/usr/local/bin/\(name)",
            "/usr/bin/\(name)"
        ]
        return extras.contains { FileManager.default.isExecutableFile(atPath: $0) }
    }

    static func detectInstalledTools() -> [CLIFormatter] {
        CLIFormatter.detectableTools.filter { isExecutableOnPATH($0.executableName) }
    }

    // MARK: - Process

    private static func execute(
        shellCommand: String,
        stdin: String,
        timeout: TimeInterval
    ) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", shellCommand]

        var env = ProcessInfo.processInfo.environment
        let extras = ["/opt/homebrew/bin", "/usr/local/bin"]
        let path = env["PATH"] ?? "/usr/bin:/bin"
        env["PATH"] = (extras + [path]).joined(separator: ":")
        process.environment = env

        let inPipe = Pipe()
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardInput = inPipe
        process.standardOutput = outPipe
        process.standardError = errPipe

        do {
            try process.run()
        } catch {
            throw RunnerError.notFound(shellCommand.split(separator: " ").first.map(String.init) ?? shellCommand)
        }

        if let data = stdin.data(using: .utf8) {
            inPipe.fileHandleForWriting.write(data)
        }
        try? inPipe.fileHandleForWriting.close()

        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning, Date() < deadline {
            Thread.sleep(forTimeInterval: 0.05)
        }
        if process.isRunning {
            process.terminate()
            throw RunnerError.timedOut
        }
        process.waitUntilExit()

        let stdout = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let stderr = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        if process.terminationStatus != 0 {
            throw RunnerError.commandFailed(status: process.terminationStatus, stderr: stderr)
        }
        if stdout.isEmpty {
            throw RunnerError.invalidOutput
        }
        return stdout
    }
}
