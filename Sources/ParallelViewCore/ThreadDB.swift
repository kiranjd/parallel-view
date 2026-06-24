import Foundation

public struct CodexThread: Codable, Equatable {
    public var id: String
    public var cwd: String
    public var createdAtMS: Int64

    public init(id: String, cwd: String, createdAtMS: Int64) {
        self.id = id
        self.cwd = cwd
        self.createdAtMS = createdAtMS
    }
}

public struct ThreadDBReader {
    public var path: String

    public init(path: String = ThreadDBReader.defaultCodexStatePath()) {
        self.path = path
    }

    public static func defaultCodexStatePath() -> String {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".codex/state_5.sqlite")
            .path
    }

    public func latestThread() -> CodexThread? {
        let query = """
        select id, cwd, coalesce(created_at_ms, created_at * 1000)
        from threads
        where archived = 0
        order by coalesce(created_at_ms, created_at * 1000) desc, id desc
        limit 1;
        """
        guard let output = runSQLite(query: query), !output.isEmpty else { return nil }
        let fields = output.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        guard fields.count >= 3, let created = Int64(fields[2]) else { return nil }
        return CodexThread(id: fields[0], cwd: fields[1], createdAtMS: created)
    }

    private func runSQLite(query: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = ["-readonly", "-batch", "-separator", "\t", path, query]

        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return nil
        }

        guard process.terminationStatus == 0 else { return nil }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
