import Foundation

/// Thread-safe owner of the in-process KataGo engine instance.
/// Reuses loaded neural networks across games and loads the larger Human SL model lazily
/// only when a human-style opponent (rank_, preaz_, proyear_) is selected.
final class KataGoEngineRuntime {
    static let shared = KataGoEngineRuntime()

    static let bundledModelName = "kata1-b6c96-s175395328-d26788732"
    static let bundledModelExtension = "txt.gz"
    static let bundledHumanModelName = "b18c384nbt-humanv0"
    static let bundledHumanModelExtension = "bin.gz"
    static let defaultThreads: Int32 = 2

    private let lock = NSLock()
    private var engine: OpaquePointer?
    private var loadedModelPath: String?
    private var loadedHumanModelPath: String?
    private(set) var lastError: String?

    init() {}

    deinit {
        if let engine {
            katago_engine_destroy(engine)
        }
    }

    static func defaultModelPath() -> String? {
        resolveResource(
            envVar: "KATAGO_MODEL_PATH",
            name: bundledModelName,
            ext: bundledModelExtension
        )
    }

    static func defaultHumanModelPath() -> String? {
        resolveResource(
            envVar: "KATAGO_HUMAN_MODEL_PATH",
            name: bundledHumanModelName,
            ext: bundledHumanModelExtension
        )
    }

    private static func resolveResource(envVar: String, name: String, ext: String) -> String? {
        if let envPath = ProcessInfo.processInfo.environment[envVar],
           FileManager.default.fileExists(atPath: envPath) {
            return envPath
        }
        let bundle = Bundle.main
        if let path = bundle.path(forResource: name, ofType: ext) {
            return path
        }
        if let path = bundle.path(forResource: name, ofType: ext, inDirectory: "Resources") {
            return path
        }
        let repoFallback = "GoBeginner/Resources/\(name).\(ext)"
        if FileManager.default.fileExists(atPath: repoFallback) {
            return repoFallback
        }
        return nil
    }

    func prepare(
        boardSize: Int,
        needHumanModel: Bool,
        modelPath: String? = nil,
        humanModelPath: String? = nil
    ) {
        guard let current = ensureEngine(modelPath: modelPath, humanModelPath: humanModelPath) else {
            return
        }
        var errorBuffer = [CChar](repeating: 0, count: 512)
        let ok = katago_engine_prepare(
            current,
            Int32(boardSize),
            needHumanModel,
            &errorBuffer,
            Int32(errorBuffer.count)
        )
        if !ok {
            let message = String(cString: errorBuffer)
            lock.lock()
            lastError = message.isEmpty ? "Failed to prepare KataGo engine." : message
            lock.unlock()
        }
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

    func chooseMove(
        in game: GoGame,
        strength: OpponentStrength,
        modelPath: String? = nil,
        humanModelPath: String? = nil
    ) -> Move {
        guard !game.isOver else { return .pass }
        guard let current = ensureEngine(modelPath: modelPath, humanModelPath: humanModelPath) else {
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
        let result: KataGoMoveResult

        switch strength {
        case .search(let settings):
            var cfg = KataGoStrengthConfig(
                mode: KATAGO_MODE_SEARCH,
                maxVisits: Int32(settings.visits),
                randomness: settings.randomness,
                maxTimeSeconds: settings.timeLimit,
                humanSLProfile: nil
            )
            result = history.withUnsafeBufferPointer { buffer in
                katago_engine_choose_move(
                    current,
                    Int32(game.size),
                    game.komi,
                    Int32(game.toPlay.rawValue),
                    buffer.baseAddress,
                    Int32(buffer.count),
                    &cfg,
                    &errorBuffer,
                    Int32(errorBuffer.count)
                )
            }
        case .humanRank, .preAZRank, .proYear:
            let profile = strength.humanSLProfile ?? "rank_12k"
            result = profile.withCString { cProfile in
                var cfg = KataGoStrengthConfig(
                    mode: KATAGO_MODE_HUMAN_SL,
                    maxVisits: 24,
                    randomness: 0.0,
                    maxTimeSeconds: 3.5,
                    humanSLProfile: cProfile
                )
                return history.withUnsafeBufferPointer { buffer in
                    katago_engine_choose_move(
                        current,
                        Int32(game.size),
                        game.komi,
                        Int32(game.toPlay.rawValue),
                        buffer.baseAddress,
                        Int32(buffer.count),
                        &cfg,
                        &errorBuffer,
                        Int32(errorBuffer.count)
                    )
                }
            }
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

    private func ensureEngine(modelPath: String?, humanModelPath: String?) -> OpaquePointer? {
        guard let resolvedMain = modelPath ?? Self.defaultModelPath() else {
            lock.lock()
            lastError = "Bundled KataGo model \(Self.bundledModelName).\(Self.bundledModelExtension) was not found."
            lock.unlock()
            return nil
        }
        let resolvedHuman = humanModelPath ?? Self.defaultHumanModelPath()

        lock.lock()
        defer { lock.unlock() }

        if let engine,
           loadedModelPath == resolvedMain,
           loadedHumanModelPath == resolvedHuman {
            return engine
        }
        if let engine {
            katago_engine_destroy(engine)
            self.engine = nil
            self.loadedModelPath = nil
            self.loadedHumanModelPath = nil
        }

        var errorBuffer = [CChar](repeating: 0, count: 512)
        let created: OpaquePointer? = resolvedMain.withCString { cMain in
            if let resolvedHuman {
                return resolvedHuman.withCString { cHuman in
                    katago_engine_create(cMain, cHuman, Self.defaultThreads, &errorBuffer, Int32(errorBuffer.count))
                }
            } else {
                return katago_engine_create(cMain, nil, Self.defaultThreads, &errorBuffer, Int32(errorBuffer.count))
            }
        }

        guard let created else {
            let message = String(cString: errorBuffer)
            lastError = message.isEmpty ? "Failed to initialize KataGo engine." : message
            return nil
        }

        self.engine = created
        self.loadedModelPath = resolvedMain
        self.loadedHumanModelPath = resolvedHuman
        self.lastError = nil
        return created
    }
}

/// Offline Go opponent powered by the embedded KataGo engine (Eigen CPU backend).
struct KataGoOpponent: GoOpponent {
    let strength: OpponentStrength
    let runtime: KataGoEngineRuntime
    let modelPath: String?
    let humanModelPath: String?

    init(
        strength: OpponentStrength,
        runtime: KataGoEngineRuntime = .shared,
        modelPath: String? = nil,
        humanModelPath: String? = nil
    ) {
        self.strength = strength
        self.runtime = runtime
        self.modelPath = modelPath
        self.humanModelPath = humanModelPath
    }

    var id: String { strength.id }
    var displayName: String { strength.displayName }

    func prepare(boardSize: Int) {
        runtime.prepare(
            boardSize: boardSize,
            needHumanModel: strength.usesHumanModel,
            modelPath: modelPath,
            humanModelPath: humanModelPath
        )
    }

    func resetGame() {
        runtime.resetGame()
    }

    func cancel() {
        runtime.cancelSearch()
    }

    func chooseMove(in game: GoGame) -> Move {
        runtime.chooseMove(
            in: game,
            strength: strength,
            modelPath: modelPath,
            humanModelPath: humanModelPath
        )
    }
}
