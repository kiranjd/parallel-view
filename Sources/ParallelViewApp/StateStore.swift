import ParallelViewCore
import Foundation

final class StateStore {
    private let url: URL

    init() {
        let root = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/ParallelView", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        url = root.appendingPathComponent("state.json")
    }

    func load() -> ManagerState {
        guard
            let data = try? Data(contentsOf: url),
            let state = try? JSONDecoder().decode(ManagerState.self, from: data)
        else {
            return ManagerState()
        }
        return state
    }

    func save(_ state: ManagerState) {
        guard let data = try? JSONEncoder.pretty.encode(state) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

private extension JSONEncoder {
    static var pretty: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}
