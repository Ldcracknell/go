import Foundation

/// Thread-safe owner of the in-process KataGo engine instance.
/// Reuses the loaded neural network across games so restarting or changing rank is fast.
final class KataGoEngineRuntime {
    static let shared = KataGoEngineRuntime()

    static let bundledModelName = "kata1-b6c96-s175395328-d26788732"
    static let bundledModelExtension = "txt.gz"
    static let defaultThreads: Int32 = 2

    private let lock = NSLock()
    private var engine: OpaquePointer?
    private var loadedModelPath: String?
    private(set) var lastError: String?

    init() {}

    deinit {
        if let engine {
            katago_engine_destroy(engine)
        }
    }

    static func defaultModelPath() -> String? {
        if let envPath = ProcessInfo.processInfo.environment["KATAGO_MODEL_PATH"],
           FileManager.default.fileExists(atPath: envPath) {
            return envPath
        }
        let bundle = Bundle.main
        if let path = bundle.path(forResource: bundledModelName, ofType: bundledModelExtension) {
            return path
        }
        if let path = bundle.path(
            forResource: bundledModelName,
            ofType: bundledModelExtension,
            inDirectory: "Resources"
        ) {
            return path
        }
        let repoFallback = "GoBeginner/Resources/\(bundledModelName).\(bundledModelExtension)"
        if FileManager.default.fileExists(atPath: repoFallback) {
            return repoFallback
        }
        return nil
    }

    func prepare(modelPath: String? = nil) {
        _ = ensureEngine(modelPath: modelPath)
    }

    func resetGame() {
        lock.lock()
        let current = engine
        lock.unlock()
        if let current {
            katago_engine_reset_game(current)
        }
    }

    func cancelSearch() {
        lock.lock()
        let current = engine
        lock.unlock()
        if let current {
            katago_engine_cancel(current)
        }
    }

    func chooseMove(in game: GoGame, level: OpponentLevel, modelPath: String? = nil) -> Move {
        guard !game.isOver else { return .pass }
        guard let current = ensureEngine(modelPath: modelPath) else {
            return .pass
        }

        let history: [KataGoHistoryMove] = game.moveHistory.compactMap { record in
            let color: Int32 = record.color == .white ? 2 : 1
            switch record.move {
            case .play(let point):
                return KataGoHistoryMove(
                    color: color,
                    isPass: 0,
                    x: Int32(point.x),
                    y: Int32(point.y)
                )
            case .pass:
                return KataGoHistoryMove(color: color, isPass: 1, x: -1, y: -1)
            case .resign:
                return nil
            }
        }

        var errorBuffer = [CChar](repeating: 0, count: 512)
        let result: KataGoMoveResult = history.withUnsafeBufferPointer { buffer in
            katago_engine_choose_move(
                current,
                Int32(game.size),
                game.komi,
                Int32(game.toPlay.rawValue),
                buffer.baseAddress,
                Int32(buffer.count),
                level.kataGoSkillLevel,
                &errorBuffer,
                Int32(errorBuffer.count)
            )
        }

        switch result.kind {
        case KATAGO_MOVE_PLAY:
            let point = Point(x: Int(result.x), y: Int(result.y))
            if game.isLegal(point) {
                return .play(point)
            }
            return .pass
        case KATAGO_MOVE_PASS:
            return .pass
        case KATAGO_MOVE_RESIGN:
            return .resign
        default:
            let message = String(cString: errorBuffer)
            lock.lock()
            lastError = message.isEmpty ? "KataGo failed to choose a move." : message
            lock.unlock()
            return .pass
        }
    }

    private func ensureEngine(modelPath: String?) -> OpaquePointer? {
        guard let resolvedPath = modelPath ?? Self.defaultModelPath() else {
            lock.lock()
            lastError = "Bundled KataGo model \(Self.bundledModelName).\(Self.bundledModelExtension) was not found."
            lock.unlock()
            return nil
        }

        lock.lock()
        defer { lock.unlock() }

        if let engine, loadedModelPath == resolvedPath {
            return engine
        }
        if let engine {
            katago_engine_destroy(engine)
            self.engine = nil
            self.loadedModelPath = nil
        }

        var errorBuffer = [CChar](repeating: 0, count: 512)
        let created = resolvedPath.withCString { cPath in
            katago_engine_create(cPath, Self.defaultThreads, &errorBuffer, Int32(errorBuffer.count))
        }
        guard let created else {
            let message = String(cString: errorBuffer)
            lastError = message.isEmpty ? "Failed to initialize KataGo engine." : message
            return nil
        }

        self.engine = created
        self.loadedModelPath = resolvedPath
        self.lastError = nil
        return created
    }
}

/// Offline Go opponent powered by the embedded KataGo engine (Eigen CPU backend).
struct KataGoOpponent: GoOpponent {
    let level: OpponentLevel
    let runtime: KataGoEngineRuntime
    let modelPath: String?

    init(
        level: OpponentLevel,
        runtime: KataGoEngineRuntime = .shared,
        modelPath: String? = nil
    ) {
        self.level = level
        self.runtime = runtime
        self.modelPath = modelPath
    }

    var id: String { level.rawValue }
    var displayName: String { level.displayName }

    func prepare() {
        runtime.prepare(modelPath: modelPath)
    }

    func resetGame() {
        runtime.resetGame()
    }

    func cancel() {
        runtime.cancelSearch()
    }

    func chooseMove(in game: GoGame) -> Move {
        runtime.chooseMove(in: game, level: level, modelPath: modelPath)
    }
}
