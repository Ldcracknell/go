#include "KataGoBridge.h"

#include <atomic>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <functional>
#include <map>
#include <memory>
#include <mutex>
#include <sstream>
#include <string>
#include <vector>

#include "main.h"
#include "core/config_parser.h"
#include "core/global.h"
#include "core/logger.h"
#include "core/rand.h"
#include "game/board.h"
#include "game/boardhistory.h"
#include "game/rules.h"
#include "neuralnet/nneval.h"
#include "neuralnet/nninterface.h"
#include "program/setup.h"
#include "search/reportedsearchvalues.h"
#include "search/search.h"
#include "search/searchparams.h"

// Minimal Version:: definitions normally provided by KataGo's CLI main.cpp.
std::string Version::getKataGoVersion() {
  return std::string("1.19.0");
}
std::string Version::getKataGoVersionForHelp() {
  return std::string("KataGo v1.19.0");
}
int Version::parseVersionNumberForTrainingData(const std::string& version) {
  std::vector<std::string> pieces = Global::split(version, '.');
  int major = 0, minor = 0, patch = 0;
  if(pieces.size() != 3 ||
     !Global::tryStringToInt(pieces[0], major) ||
     !Global::tryStringToInt(pieces[1], minor) ||
     !Global::tryStringToInt(pieces[2], patch))
    return 11900;
  return major * 10000 + minor * 100 + patch;
}
int Version::getKataGoVersionNumberForTrainingData() {
  return 11900;
}
int Version::getBackendCodeForTrainingData() {
  return 6; // Eigen backend code
}
std::string Version::getKataGoVersionFullInfo() {
  return std::string("KataGo v1.19.0 (Eigen CPU backend)");
}
std::string Version::getGitRevision() {
  return std::string("<omitted>");
}
std::string Version::getGitRevisionWithBackend() {
  return std::string("<omitted>-eigen");
}

namespace {

std::once_flag gKataGoGlobalInitOnce;

void ensureKataGoGlobalInit() {
  std::call_once(gKataGoGlobalInitOnce, []() {
    Board::initHash();
    ScoreValue::initTables();
    NeuralNet::globalInitialize();
  });
}

void writeError(char* errorBuf, int32_t errorBufSize, const std::string& msg) {
  if(errorBuf == nullptr || errorBufSize <= 0)
    return;
  std::snprintf(errorBuf, static_cast<size_t>(errorBufSize), "%s", msg.c_str());
}

struct SkillProfile {
  int64_t maxVisits;
  double maxTime;
  double rootPolicyTemperature;
  double rootPolicyTemperatureEarly;
  double wideRootNoise;
  double chosenMoveTemperatureEarly;
  double chosenMoveTemperature;
  double chosenMoveTemperatureHalflife;
  double chosenMoveSubtract;
  double chosenMovePrune;
  bool useLcbForSelection;
  double resignThreshold;
  int resignConsecTurns;
  double resignMinScoreDiff9;
  double resignMinScoreDiff19;
};

// Skill level profiles tuned for bundled kata1-b6c96 on iPhone 14 (2 P-cores, Eigen NEON).
// Lower ranks use single-evaluation neural-net policy sampling with higher policy/selection
// temperature; higher ranks add MCTS search visits and tighten temperature / enable LCB.
SkillProfile profileForLevel(KataGoSkillLevel level) {
  switch(level) {
    case KATAGO_LEVEL_12K:
      return SkillProfile{
        /*maxVisits*/ 1,
        /*maxTime*/ 2.0,
        /*rootPolicyTemperature*/ 1.50,
        /*rootPolicyTemperatureEarly*/ 1.60,
        /*wideRootNoise*/ 0.0,
        /*chosenMoveTemperatureEarly*/ 1.10,
        /*chosenMoveTemperature*/ 0.95,
        /*chosenMoveTemperatureHalflife*/ 30.0,
        /*chosenMoveSubtract*/ 0.0,
        /*chosenMovePrune*/ 0.0,
        /*useLcbForSelection*/ false,
        /*resignThreshold*/ -0.95,
        /*resignConsecTurns*/ 5,
        /*resignMinScoreDiff9*/ 20.0,
        /*resignMinScoreDiff19*/ 35.0
      };
    case KATAGO_LEVEL_8K:
      return SkillProfile{
        /*maxVisits*/ 1,
        /*maxTime*/ 2.0,
        /*rootPolicyTemperature*/ 1.25,
        /*rootPolicyTemperatureEarly*/ 1.35,
        /*wideRootNoise*/ 0.0,
        /*chosenMoveTemperatureEarly*/ 0.85,
        /*chosenMoveTemperature*/ 0.70,
        /*chosenMoveTemperatureHalflife*/ 30.0,
        /*chosenMoveSubtract*/ 0.0,
        /*chosenMovePrune*/ 0.0,
        /*useLcbForSelection*/ false,
        /*resignThreshold*/ -0.95,
        /*resignConsecTurns*/ 5,
        /*resignMinScoreDiff9*/ 20.0,
        /*resignMinScoreDiff19*/ 35.0
      };
    case KATAGO_LEVEL_4K:
      return SkillProfile{
        /*maxVisits*/ 8,
        /*maxTime*/ 2.0,
        /*rootPolicyTemperature*/ 1.15,
        /*rootPolicyTemperatureEarly*/ 1.20,
        /*wideRootNoise*/ 0.05,
        /*chosenMoveTemperatureEarly*/ 0.65,
        /*chosenMoveTemperature*/ 0.45,
        /*chosenMoveTemperatureHalflife*/ 25.0,
        /*chosenMoveSubtract*/ 0.0,
        /*chosenMovePrune*/ 0.0,
        /*useLcbForSelection*/ false,
        /*resignThreshold*/ -0.93,
        /*resignConsecTurns*/ 4,
        /*resignMinScoreDiff9*/ 15.0,
        /*resignMinScoreDiff19*/ 25.0
      };
    case KATAGO_LEVEL_1D:
    default:
      return SkillProfile{
        /*maxVisits*/ 48,
        /*maxTime*/ 2.0,
        /*rootPolicyTemperature*/ 1.0,
        /*rootPolicyTemperatureEarly*/ 1.0,
        /*wideRootNoise*/ 0.0,
        /*chosenMoveTemperatureEarly*/ 0.25,
        /*chosenMoveTemperature*/ 0.10,
        /*chosenMoveTemperatureHalflife*/ 20.0,
        /*chosenMoveSubtract*/ 0.5,
        /*chosenMovePrune*/ 1.0,
        /*useLcbForSelection*/ true,
        /*resignThreshold*/ -0.92,
        /*resignConsecTurns*/ 3,
        /*resignMinScoreDiff9*/ 12.0,
        /*resignMinScoreDiff19*/ 20.0
      };
  }
}

ConfigParser makeBaseConfig(int numThreads, int boardSize) {
  std::map<std::string, std::string> kvs;
  kvs["logToStderr"] = "false";
  kvs["logAllGTPCommunication"] = "false";
  kvs["logSearchInfo"] = "false";
  kvs["rules"] = "chinese";
  kvs["numSearchThreads"] = std::to_string(numThreads);
  kvs["maxVisits"] = "48";
  kvs["maxTime"] = "2.0";
  // Keep NN cache modest (~32k entries) so memory stays well under 80 MB on iPhone 14.
  kvs["nnCacheSizePowerOfTwo"] = "15";
  kvs["nnMutexPoolSizePowerOfTwo"] = "12";
  kvs["maxBoardSizeForNNBuffer"] = std::to_string(boardSize);
  kvs["requireMaxBoardSize"] = "true";
  kvs["conservativePass"] = "false";
  return ConfigParser(kvs);
}

SearchParams buildSearchParams(int numThreads, int boardSize, KataGoSkillLevel level) {
  ConfigParser cfg = makeBaseConfig(numThreads, boardSize);
  SearchParams params = Setup::loadSingleParams(cfg, Setup::SETUP_FOR_GTP, false);
  const SkillProfile p = profileForLevel(level);
  params.numThreads = (p.maxVisits <= 1) ? 1 : numThreads;
  params.maxVisits = p.maxVisits;
  params.maxPlayouts = p.maxVisits;
  params.maxTime = p.maxTime;
  params.rootPolicyTemperature = p.rootPolicyTemperature;
  params.rootPolicyTemperatureEarly = p.rootPolicyTemperatureEarly;
  params.wideRootNoise = p.wideRootNoise;
  params.chosenMoveTemperatureEarly = p.chosenMoveTemperatureEarly;
  params.chosenMoveTemperature = p.chosenMoveTemperature;
  params.chosenMoveTemperatureHalflife = p.chosenMoveTemperatureHalflife;
  params.chosenMoveSubtract = p.chosenMoveSubtract;
  params.chosenMovePrune = p.chosenMovePrune;
  params.useLcbForSelection = p.useLcbForSelection;
  params.conservativePass = false;
  return params;
}

Rules makeAppRules(double komi) {
  // Matches GoBeginner's rules exactly: Chinese area scoring, positional superko,
  // suicide illegal, dead stones must be captured before passing (friendlyPassOk = false).
  Rules rules;
  rules.koRule = Rules::KO_POSITIONAL;
  rules.scoringRule = Rules::SCORING_AREA;
  rules.taxRule = Rules::TAX_NONE;
  rules.multiStoneSuicideLegal = false;
  rules.hasButton = false;
  rules.whiteHandicapBonusRule = Rules::WHB_ZERO;
  rules.friendlyPassOk = false;
  rules.komi = static_cast<float>(komi);
  return rules;
}

Player toKataPlayer(int32_t color) {
  return (color == 2) ? P_WHITE : P_BLACK;
}

} // namespace

struct KataGoEngine {
  std::string modelPath;
  int32_t numThreads = 2;
  int32_t activeBoardSize = 0;
  std::string internalModelName;

  std::unique_ptr<Logger> logger;
  std::unique_ptr<NNEvaluator> nnEval;
  std::unique_ptr<Search> search;
  KataGoSkillLevel activeLevel = KATAGO_LEVEL_12K;
  int consecResignTurns = 0;

  std::atomic<bool> shouldStop{false};
  std::mutex mutex;

  void ensureEvaluatorLocked(int32_t boardSize) {
    if(nnEval != nullptr && activeBoardSize == boardSize)
      return;

    search.reset();
    nnEval.reset();
    activeBoardSize = 0;

    ConfigParser cfg = makeBaseConfig(numThreads, boardSize);
    Rand seedRand;
    NNEvaluator* rawEval = Setup::initializeNNEvaluator(
      modelPath,
      modelPath,
      std::string(),
      cfg,
      *logger,
      seedRand,
      numThreads,
      boardSize,
      boardSize,
      Setup::MaxBatchSizeRequest::fromConcurrency(),
      /*defaultRequireExactNNLen*/ true,
      /*disableFP16*/ true,
      Setup::SETUP_FOR_GTP
    );
    nnEval.reset(rawEval);
    activeBoardSize = boardSize;
    internalModelName = nnEval->getInternalModelName();
  }

  void ensureSearchLocked(int32_t boardSize, KataGoSkillLevel level) {
    SearchParams params = buildSearchParams(numThreads, boardSize, level);
    if(search == nullptr) {
      Rand seedRand;
      std::string randSeed = Global::uint64ToHexString(seedRand.nextUInt64());
      search = std::make_unique<Search>(params, nnEval.get(), logger.get(), randSeed);
      activeLevel = level;
    } else if(activeLevel != level) {
      search->setParams(params);
      activeLevel = level;
    }
  }
};

extern "C" {

KataGoEngine* katago_engine_create(
  const char* modelPath,
  int32_t numThreads,
  char* errorBuf,
  int32_t errorBufSize
) {
  if(modelPath == nullptr || modelPath[0] == '\0') {
    writeError(errorBuf, errorBufSize, "Model path is empty.");
    return nullptr;
  }

  try {
    ensureKataGoGlobalInit();
    auto engine = std::make_unique<KataGoEngine>();
    engine->modelPath = modelPath;
    engine->numThreads = (numThreads > 0 && numThreads <= 8) ? numThreads : 2;
    engine->logger = std::make_unique<Logger>(nullptr, false, false, false, false);

    // Eagerly validate that the bundled model loads cleanly (default 9x9 buffer;
    // switches transparently if the first game is 19x19).
    engine->ensureEvaluatorLocked(9);
    return engine.release();
  } catch(const std::exception& e) {
    writeError(errorBuf, errorBufSize, e.what());
    return nullptr;
  } catch(...) {
    writeError(errorBuf, errorBufSize, "Unknown error initializing KataGo.");
    return nullptr;
  }
}

void katago_engine_destroy(KataGoEngine* engine) {
  if(engine == nullptr)
    return;
  engine->shouldStop.store(true, std::memory_order_release);
  {
    std::lock_guard<std::mutex> lock(engine->mutex);
    engine->search.reset();
    engine->nnEval.reset();
  }
  delete engine;
}

void katago_engine_cancel(KataGoEngine* engine) {
  if(engine == nullptr)
    return;
  engine->shouldStop.store(true, std::memory_order_release);
}

void katago_engine_reset_game(KataGoEngine* engine) {
  if(engine == nullptr)
    return;
  engine->shouldStop.store(true, std::memory_order_release);
  std::lock_guard<std::mutex> lock(engine->mutex);
  engine->consecResignTurns = 0;
  if(engine->search != nullptr)
    engine->search->clearSearch();
}

const char* katago_engine_model_name(const KataGoEngine* engine) {
  if(engine == nullptr)
    return "";
  return engine->internalModelName.c_str();
}

KataGoMoveResult katago_engine_choose_move(
  KataGoEngine* engine,
  int32_t boardSize,
  double komi,
  int32_t toPlay,
  const KataGoHistoryMove* history,
  int32_t historyCount,
  KataGoSkillLevel level,
  char* errorBuf,
  int32_t errorBufSize
) {
  KataGoMoveResult out;
  out.kind = KATAGO_MOVE_ERROR;
  out.x = -1;
  out.y = -1;
  out.visits = 0;
  out.winrateForPlayer = 0.5;
  out.scoreLeadForPlayer = 0.0;

  if(engine == nullptr) {
    writeError(errorBuf, errorBufSize, "KataGo engine is null.");
    return out;
  }
  if(boardSize != 9 && boardSize != 19) {
    writeError(errorBuf, errorBufSize, "Unsupported board size (expected 9 or 19).");
    return out;
  }

  std::lock_guard<std::mutex> lock(engine->mutex);
  engine->shouldStop.store(false, std::memory_order_release);

  try {
    engine->ensureEvaluatorLocked(boardSize);
    engine->ensureSearchLocked(boardSize, level);

    Rules rules = makeAppRules(komi);
    Board board(boardSize, boardSize);
    BoardHistoryModes modes = Search::resolveHistoryModes(engine->search->searchParams, engine->nnEval.get());
    BoardHistory hist(board, P_BLACK, rules, 0, modes);

    if(historyCount < 0)
      historyCount = 0;
    if(historyCount <= 1)
      engine->consecResignTurns = 0;

    for(int32_t i = 0; i < historyCount; ++i) {
      const KataGoHistoryMove& hm = history[i];
      Player pla = toKataPlayer(hm.color);
      Loc loc = hm.isPass ? Board::PASS_LOC : Location::getLoc(hm.x, hm.y, boardSize);
      if(hist.isLegal(board, loc, pla)) {
        hist.makeBoardMoveAssumeLegal(board, loc, pla, nullptr);
      } else {
        // Fallback for non-standard setups: force move without crashing.
        hist.makeBoardMoveTolerant(board, loc, pla);
      }
    }

    Player movePla = toKataPlayer(toPlay);
    engine->search->setPosition(movePla, board, hist);

    std::function<bool()> shouldStopEarly = [engine]() -> bool {
      return engine->shouldStop.load(std::memory_order_acquire);
    };
    engine->search->runWholeSearch(movePla, &shouldStopEarly);

    Loc chosen = engine->search->getChosenMoveLoc();
    out.visits = engine->search->getRootVisits();

    ReportedSearchValues vals;
    bool hasVals = engine->search->getRootValues(vals);
    if(!hasVals)
      hasVals = engine->search->getRootRawNNValues(vals);

    if(hasVals) {
      double myWinLoss = (movePla == P_WHITE) ? vals.winLossValue : -vals.winLossValue;
      double myLead = (movePla == P_WHITE) ? vals.lead : -vals.lead;
      out.winrateForPlayer = 0.5 * (myWinLoss + 1.0);
      out.scoreLeadForPlayer = myLead;

      const SkillProfile profile = profileForLevel(level);
      const int minMoves = static_cast<int>(0.40 * boardSize * boardSize);
      const double minScoreDiff = (boardSize == 9) ? profile.resignMinScoreDiff9 : profile.resignMinScoreDiff19;
      if(historyCount >= minMoves && myWinLoss < profile.resignThreshold && myLead <= -minScoreDiff) {
        engine->consecResignTurns += 1;
        if(engine->consecResignTurns >= profile.resignConsecTurns) {
          out.kind = KATAGO_MOVE_RESIGN;
          return out;
        }
      } else {
        engine->consecResignTurns = 0;
      }
    }

    if(chosen == Board::NULL_LOC || chosen == Board::PASS_LOC) {
      out.kind = KATAGO_MOVE_PASS;
      return out;
    }

    out.kind = KATAGO_MOVE_PLAY;
    out.x = Location::getX(chosen, boardSize);
    out.y = Location::getY(chosen, boardSize);
    return out;
  } catch(const std::exception& e) {
    writeError(errorBuf, errorBufSize, e.what());
    return out;
  } catch(...) {
    writeError(errorBuf, errorBufSize, "Unknown error during KataGo move search.");
    return out;
  }
}

} // extern "C"
