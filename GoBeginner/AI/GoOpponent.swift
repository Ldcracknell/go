import Foundation

/// A local Go opponent.
protocol GoOpponent {
    var id: String { get }
    var displayName: String { get }

    func prepare(boardSize: Int)
    func resetGame()
    func cancel()
    func chooseMove(in game: GoGame) -> Move
}

extension GoOpponent {
    func prepare(boardSize: Int) {}
    func resetGame() {}
    func cancel() {}
}

/// All 29 human ranks supported by KataGo's Human SL model (20k through 9d).
enum HumanRank: String, CaseIterable, Identifiable, Hashable {
    case k20 = "20k"
    case k19 = "19k"
    case k18 = "18k"
    case k17 = "17k"
    case k16 = "16k"
    case k15 = "15k"
    case k14 = "14k"
    case k13 = "13k"
    case k12 = "12k"
    case k11 = "11k"
    case k10 = "10k"
    case k9 = "9k"
    case k8 = "8k"
    case k7 = "7k"
    case k6 = "6k"
    case k5 = "5k"
    case k4 = "4k"
    case k3 = "3k"
    case k2 = "2k"
    case k1 = "1k"
    case d1 = "1d"
    case d2 = "2d"
    case d3 = "3d"
    case d4 = "4d"
    case d5 = "5d"
    case d6 = "6d"
    case d7 = "7d"
    case d8 = "8d"
    case d9 = "9d"

    var id: String { rawValue }
    var displayName: String { rawValue }
}

/// High-level strength mode chosen in the setup menu.
enum StrengthStyle: String, CaseIterable, Identifiable, Hashable {
    case humanRank
    case preAZRank
    case proYear
    case visitsAndRandomness

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .humanRank: return "Human rank"
        case .preAZRank: return "Pre-AlphaZero rank"
        case .proYear: return "Pro year"
        case .visitsAndRandomness: return "Visits & randomness"
        }
    }
}

/// Optional quick-fill presets for Visits & randomness mode (do not restrict the sliders).
enum SearchPreset: String, CaseIterable, Identifiable, Hashable {
    case kyu12
    case kyu8
    case kyu4
    case dan1

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .kyu12: return "12k"
        case .kyu8: return "8k"
        case .kyu4: return "4k"
        case .dan1: return "1d"
        }
    }

    var settings: SearchSettings {
        switch self {
        case .kyu12:
            return SearchSettings(visits: 1, randomness: 1.0, timeLimit: 2.0)
        case .kyu8:
            return SearchSettings(visits: 1, randomness: 0.70, timeLimit: 2.0)
        case .kyu4:
            return SearchSettings(visits: 8, randomness: 0.45, timeLimit: 2.0)
        case .dan1:
            return SearchSettings(visits: 48, randomness: 0.10, timeLimit: 2.0)
        }
    }

    static func restored(from stored: String?) -> SearchPreset {
        switch stored {
        case "12k", "kyu12", "strong": return .kyu12
        case "8k", "kyu8": return .kyu8
        case "4k", "kyu4": return .kyu4
        case "1d", "dan1": return .dan1
        default: return .kyu12
        }
    }
}

/// Adjustable KataGo search strength controls tuned to stay playable on iPhone 14.
struct SearchSettings: Equatable, Hashable {
    static let minVisits = 1
    static let maxVisits = 200
    static let minRandomness = 0.0
    static let maxRandomness = 1.0
    static let minTimeLimit = 0.5
    static let maxTimeLimit = 10.0

    var visits: Int
    var randomness: Double
    var timeLimit: Double

    init(visits: Int, randomness: Double, timeLimit: Double) {
        self.visits = min(max(visits, Self.minVisits), Self.maxVisits)
        let clampedRandom = min(max(randomness, Self.minRandomness), Self.maxRandomness)
        self.randomness = (clampedRandom * 20).rounded() / 20
        let clampedTime = min(max(timeLimit, Self.minTimeLimit), Self.maxTimeLimit)
        self.timeLimit = (clampedTime * 2).rounded() / 2
    }

    var randomnessPercent: Int {
        Int((randomness * 100).rounded())
    }

    var matchingPreset: SearchPreset? {
        for preset in SearchPreset.allCases {
            let p = preset.settings
            if visits == p.visits &&
                abs(randomness - p.randomness) < 0.001 &&
                abs(timeLimit - p.timeLimit) < 0.001 {
                return preset
            }
        }
        return nil
    }
}

/// Concrete KataGo opponent configuration chosen on the setup menu.
enum OpponentStrength: Equatable, Hashable {
    static let minProYear = 1800
    static let maxProYear = 2023
    static let allProYears: [Int] = Array(minProYear...maxProYear)

    case humanRank(HumanRank)
    case preAZRank(HumanRank)
    case proYear(Int)
    case search(SearchSettings)

    var usesHumanModel: Bool {
        switch self {
        case .humanRank, .preAZRank, .proYear:
            return true
        case .search:
            return false
        }
    }

    /// Exact KataGo `humanSLProfile` identifier, or nil for Visits & randomness mode.
    var humanSLProfile: String? {
        switch self {
        case .humanRank(let rank):
            return "rank_\(rank.rawValue)"
        case .preAZRank(let rank):
            return "preaz_\(rank.rawValue)"
        case .proYear(let year):
            let clamped = min(max(year, Self.minProYear), Self.maxProYear)
            return "proyear_\(clamped)"
        case .search:
            return nil
        }
    }

    var id: String {
        switch self {
        case .humanRank(let rank):
            return "rank_\(rank.rawValue)"
        case .preAZRank(let rank):
            return "preaz_\(rank.rawValue)"
        case .proYear(let year):
            return "proyear_\(year)"
        case .search(let settings):
            return "search_\(settings.visits)_\(settings.randomnessPercent)_\(Int((settings.timeLimit * 10).rounded()))"
        }
    }

    var displayName: String {
        switch self {
        case .humanRank(let rank):
            return rank.displayName
        case .preAZRank(let rank):
            return "pre-AZ \(rank.displayName)"
        case .proYear(let year):
            return "Pro \(year)"
        case .search(let settings):
            if let preset = settings.matchingPreset {
                return preset.displayName
            }
            return "\(settings.visits)v · \(settings.randomnessPercent)%"
        }
    }

    func makeOpponent() -> GoOpponent {
        KataGoOpponent(strength: self)
    }
}

enum PlayMode: Equatable {
    case ai(OpponentStrength)
    case twoPlayers
}

struct GameSetup: Equatable {
    var size: Int
    var mode: PlayMode
}

/// Full setup menu state persisted across launches.
struct MenuSelection: Equatable {
    var twoPlayers: Bool
    var style: StrengthStyle
    var humanRank: HumanRank
    var preAZRank: HumanRank
    var proYear: Int
    var search: SearchSettings
    var boardSize: Int

    var activeStrength: OpponentStrength {
        switch style {
        case .humanRank:
            return .humanRank(humanRank)
        case .preAZRank:
            return .preAZRank(preAZRank)
        case .proYear:
            return .proYear(proYear)
        case .visitsAndRandomness:
            return .search(search)
        }
    }

    var gameSetup: GameSetup {
        if twoPlayers {
            return GameSetup(size: boardSize, mode: .twoPlayers)
        }
        return GameSetup(size: boardSize, mode: .ai(activeStrength))
    }
}

enum MenuMemory {
    static let modeKey = "menu.mode"
    static let legacyLevelKey = "menu.level"
    static let styleKey = "menu.strengthStyle"
    static let humanRankKey = "menu.humanRank"
    static let preAZRankKey = "menu.preAZRank"
    static let proYearKey = "menu.proYear"
    static let searchVisitsKey = "menu.searchVisits"
    static let searchRandomnessKey = "menu.searchRandomness"
    static let searchTimeLimitKey = "menu.searchTimeLimit"
    static let sizeKey = "menu.boardSize"

    static func load(from defaults: UserDefaults = .standard) -> MenuSelection {
        let twoPlayers = defaults.string(forKey: modeKey) == "twoPlayers"
        let storedSize = defaults.integer(forKey: sizeKey)
        let boardSize = storedSize == 19 ? 19 : 9

        let humanRank = defaults.string(forKey: humanRankKey).flatMap(HumanRank.init(rawValue:)) ?? .k12
        let preAZRank = defaults.string(forKey: preAZRankKey).flatMap(HumanRank.init(rawValue:)) ?? .k12

        let storedYear = defaults.object(forKey: proYearKey) as? Int
        let proYear = min(max(storedYear ?? OpponentStrength.maxProYear, OpponentStrength.minProYear), OpponentStrength.maxProYear)

        let search: SearchSettings
        if let visits = defaults.object(forKey: searchVisitsKey) as? Int,
           let randomness = defaults.object(forKey: searchRandomnessKey) as? Double,
           let timeLimit = defaults.object(forKey: searchTimeLimitKey) as? Double {
            search = SearchSettings(visits: visits, randomness: randomness, timeLimit: timeLimit)
        } else if let legacy = defaults.string(forKey: legacyLevelKey) {
            search = SearchPreset.restored(from: legacy).settings
        } else {
            search = SearchPreset.kyu12.settings
        }

        let style: StrengthStyle
        if let rawStyle = defaults.string(forKey: styleKey),
           let parsed = StrengthStyle(rawValue: rawStyle) {
            style = parsed
        } else if defaults.string(forKey: legacyLevelKey) != nil {
            style = .visitsAndRandomness
        } else {
            style = .humanRank
        }

        return MenuSelection(
            twoPlayers: twoPlayers,
            style: style,
            humanRank: humanRank,
            preAZRank: preAZRank,
            proYear: proYear,
            search: search,
            boardSize: boardSize
        )
    }

    static func save(_ selection: MenuSelection, to defaults: UserDefaults = .standard) {
        defaults.set(selection.twoPlayers ? "twoPlayers" : "ai", forKey: modeKey)
        defaults.set(selection.style.rawValue, forKey: styleKey)
        defaults.set(selection.humanRank.rawValue, forKey: humanRankKey)
        defaults.set(selection.preAZRank.rawValue, forKey: preAZRankKey)
        defaults.set(selection.proYear, forKey: proYearKey)
        defaults.set(selection.search.visits, forKey: searchVisitsKey)
        defaults.set(selection.search.randomness, forKey: searchRandomnessKey)
        defaults.set(selection.search.timeLimit, forKey: searchTimeLimitKey)
        defaults.set(selection.boardSize == 19 ? 19 : 9, forKey: sizeKey)
    }
}
