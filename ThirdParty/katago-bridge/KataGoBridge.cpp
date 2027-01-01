#include "KataGoBridge.h"

#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <functional>
#include <map>
#include <memory>
#include <mutex>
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
#include "neuralnet/sgfmetadata.h"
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

struct ResignPolicy {
  double threshold;
  int consecTurns;
  double minScoreDiff9;
  double minScoreDiff19;
};

bool isStrongHumanSLProfile(const std::string& profile) {
  return profile == "rank_9d" ||
         profile == "preaz_9d" ||
         Global::isPrefix(profile, "proyear_");
}

ConfigParser makeMainConfig(int numThreads, int boardSize) {
  std::map<std::string, std::string> kvs;
  kvs["logToStderr"] = "false";
  kvs["logAllGTPCommunication"] = "false";
  kvs["logSearchInfo"] = "false";
  kvs["rules"] = "chinese";
  kvs["numSearchThreads"] = std::to_string(numThreads);
  kvs["maxVisits"] = "48";
  kvs["maxTime"] = "2.0";
  // Keep NN cache modest (~32k entries) so memory stays low on iPhone 14.
  kvs["nnCacheSizePowerOfTwo"] = "15";
  kvs["nnMutexPoolSizePowerOfTwo"] = "12";
  kvs["maxBoardSizeForNNBuffer"] = std::to_string(boardSize);
  kvs["requireMaxBoardSize"] = "true";
  kvs["conservativePass"] = "false";
  return ConfigParser(kvs);
}

ConfigParser makeHumanEvalConfig(int boardSize) {
  // Human SL model only runs a single root evaluation per move, so 1 thread and a tiny
  // cache (2048 entries) keep memory overhead minimal on iPhone 14.
  std::map<std::string, std::string> kvs;
  kvs["logToStderr"] = "false";
  kvs["logAllGTPCommunication"] = "false";
  kvs["logSearchInfo"] = "false";
  kvs["rules"] = "chinese";
  kvs["numSearchThreads"] = "1";
  kvs["nnCacheSizePowerOfTwo"] = "11";
  kvs["nnMutexPoolSizePowerOfTwo"] = "9";
  kvs["maxBoardSizeForNNBuffer"] = std::to_string(boardSize);
  kvs["requireMaxBoardSize"] = "true";
  return ConfigParser(kvs);
}

SearchParams buildSearchModeParams(
  int numThreads,
  int boardSize,
  const KataGoStrengthConfig& config,
  ResignPolicy& resignOut
) {
  const int32_t visits = std::clamp(config.maxVisits, 1, 200);
  const double r = std::clamp(config.randomness, 0.0, 1.0);
  const double maxTime = std::clamp(config.maxTimeSeconds, 0.5, 10.0);

  ConfigParser cfg = makeMainConfig(numThreads, boardSize);
  SearchParams params = Setup::loadSingleParams(cfg, Setup::SETUP_FOR_GTP, false);

  // Smoothly map randomness in [0.0, 1.0] to KataGo's policy/selection temperatures.
  // Presets align cleanly:
  //   12k: visits=1,  randomness=1.00 -> rootTemp=1.50 (1.60 early), chosenTemp=0.95 (1.10 early)
  //   8k:  visits=1,  randomness=0.70 -> rootTemp=1.33 (1.40 early), chosenTemp=0.67 (0.82 early)
  //   4k:  visits=8,  randomness=0.45 -> rootTemp=1.19 (1.24 early), chosenTemp=0.43 (0.58 early), wideRootNoise=0.04
  //   1d:  visits=48, randomness=0.10 -> rootTemp=1.00 (1.00 early), chosenTemp=0.10 (0.25 early), LCB=true
  const double policyScale = (r > 0.10) ? ((r - 0.10) / 0.90) : 0.0;
  const double rootPolicyTemp = 1.0 + 0.50 * policyScale;
  const double rootPolicyTempEarly = rootPolicyTemp + (r > 0.10 ? 0.10 * r : 0.0);
  const double chosenTemp = 0.95 * r;
  const double chosenTempEarly = (r <= 1e-6) ? 0.0 : std::min(1.10, chosenTemp + 0.15);
  const bool strongSelection = (visits >= 16 && r <= 0.20);

  params.numThreads = (visits <= 1) ? 1 : numThreads;
  params.maxVisits = visits;
  params.maxPlayouts = visits;
  params.maxTime = maxTime;
  params.rootPolicyTemperature = rootPolicyTemp;
  params.rootPolicyTemperatureEarly = rootPolicyTempEarly;
  params.wideRootNoise = (visits > 1 && r > 0.20) ? (0.08 * r) : 0.0;
  params.chosenMoveTemperature = chosenTemp;
  params.chosenMoveTemperatureEarly = chosenTempEarly;
  params.chosenMoveTemperatureHalflife = strongSelection ? 20.0 : 30.0;
  params.chosenMoveSubtract = strongSelection ? 0.5 : 0.0;
  params.chosenMovePrune = strongSelection ? 1.0 : 0.0;
  params.useLcbForSelection = strongSelection;
  params.conservativePass = false;

  if(strongSelection) {
    resignOut = ResignPolicy{-0.92, 3, 12.0, 20.0};
  } else if(visits >= 6) {
    resignOut = ResignPolicy{-0.93, 4, 15.0, 25.0};
  } else {
    resignOut = ResignPolicy{-0.95, 5, 20.0, 35.0};
  }
  return params;
}

SearchParams buildHumanSLParams(
  int numThreads,
  int boardSize,
  const std::string& profileStr,
  ResignPolicy& resignOut
) {
  const bool strongProfile = isStrongHumanSLProfile(profileStr);
  ConfigParser cfg = makeMainConfig(numThreads, boardSize);
  SearchParams params = Setup::loadSingleParams(cfg, Setup::SETUP_FOR_GTP, true);

  params.humanSLProfile = SGFMetadata::getProfile(profileStr);
  params.humanSLChosenMoveProp = 1.0;
  params.humanSLChosenMoveIgnorePass = true;
  params.humanSLRootExploreProbWeightful = 0.0;
  params.humanSLPlaExploreProbWeightless = 0.0;
  params.humanSLPlaExploreProbWeightful = 0.0;
  params.humanSLOppExploreProbWeightless = 0.0;
  params.humanSLOppExploreProbWeightful = 0.0;

  // Keep humanSL evaluation to a single root NN pass per move so 19x19 stays fast on iPhone 14.
  params.rootNumSymmetriesToSample = 1;
  params.ignorePreRootHistory = false;
  params.useLcbForSelection = false;
  params.useUncertainty = false;
  params.subtreeValueBiasFactor = 0.0;
  params.useNoisePruning = false;
  params.chosenMoveSubtract = 0.0;
  params.chosenMovePrune = 0.0;
  params.conservativePass = false;

  if(strongProfile) {
    // Follows KataGo's gtp_human9d_search_example.cfg, sized for snappy iPhone 14 response:
    // 1 root eval of b18c384nbt-humanv0 + up to 80 fast MCTS visits on b6c96.
    params.numThreads = numThreads;
    params.maxVisits = 80;
    params.maxPlayouts = 80;
    params.maxTime = 3.5;
    params.humanSLChosenMovePiklLambda = 0.08;
    params.humanSLRootExploreProbWeightless = 0.8;
    params.humanSLCpuctExploration = 0.50;
    params.humanSLCpuctPermanent = 2.0;
    params.chosenMoveTemperatureEarly = 0.70;
    params.chosenMoveTemperature = 0.25;
    params.chosenMoveTemperatureHalflife = 30.0;
    params.chosenMoveTemperatureOnlyBelowProb = 1.0;
    params.winLossUtilityFactor = 1.0;
    params.staticScoreUtilityFactor = 0.50;
    params.dynamicScoreUtilityFactor = 0.50;
    resignOut = ResignPolicy{-0.98, 8, 15.0, 20.0};
  } else {
    // Follows KataGo's gtp_human5k_example.cfg:
    // 1 root eval of b18c384nbt-humanv0 picks human-like moves for rank_20k..8d / preaz_20k..8d,
    // while 24 fast b6c96 visits handle accurate pass/resign judgment.
    params.numThreads = numThreads;
    params.maxVisits = 24;
    params.maxPlayouts = 24;
    params.maxTime = 3.0;
    params.humanSLChosenMovePiklLambda = 1000000000.0;
    params.humanSLRootExploreProbWeightless = 0.0;
    params.humanSLCpuctExploration = 1.0;
    params.humanSLCpuctPermanent = 0.2;
    params.chosenMoveTemperatureEarly = 0.85;
    params.chosenMoveTemperature = 0.70;
    params.chosenMoveTemperatureHalflife = 80.0;
    params.chosenMoveTemperatureOnlyBelowProb = 0.01;
    params.winLossUtilityFactor = 1.0;
    params.staticScoreUtilityFactor = 0.30;
    params.dynamicScoreUtilityFactor = 0.0;
    resignOut = ResignPolicy{-0.99, 12, 22.0, 40.0};
  }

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
  std::string humanModelPath;
  int32_t numThreads = 2;
  int32_t activeBoardSize = 0;
  int32_t activeHumanBoardSize = 0;
  bool searchHasHumanEval = false;
  std::string internalModelName;

  std::unique_ptr<Logger> logger;
  std::unique_ptr<NNEvaluator> nnEval;
  std::unique_ptr<NNEvaluator> humanEval;
  std::unique_ptr<Search> search;
  int consecResignTurns = 0;

  std::atomic<bool> shouldStop{false};
  std::mutex mutex;

  void ensureMainEvaluatorLocked(int32_t boardSize) {
    if(nnEval != nullptr && activeBoardSize == boardSize)
      return;

    search.reset();
    nnEval.reset();
    activeBoardSize = 0;
    searchHasHumanEval = false;

    ConfigParser cfg = makeMainConfig(numThreads, boardSize);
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

  void ensureHumanEvaluatorLocked(int32_t boardSize, bool needed) {
    if(!needed) {
      if(humanEval != nullptr) {
        if(searchHasHumanEval) {
          search.reset();
          searchHasHumanEval = false;
        }
        humanEval.reset();
        activeHumanBoardSize = 0;
      }
      return;
    }

    if(humanEval != nullptr && activeHumanBoardSize == boardSize)
      return;

    if(humanModelPath.empty())
      throw StringError("Bundled human SL model path was not configured.");

    search.reset();
    humanEval.reset();
    activeHumanBoardSize = 0;
    searchHasHumanEval = false;

    ConfigParser hcfg = makeHumanEvalConfig(boardSize);
    Rand seedRand;
    NNEvaluator* rawHuman = Setup::initializeNNEvaluator(
      humanModelPath,
      humanModelPath,
      std::string(),
      hcfg,
      *logger,
      seedRand,
      1,
      boardSize,
      boardSize,
      Setup::MaxBatchSizeRequest::fromConcurrency(),
      /*defaultRequireExactNNLen*/ true,
      /*disableFP16*/ true,
      Setup::SETUP_FOR_GTP
    );
    humanEval.reset(rawHuman);
    activeHumanBoardSize = boardSize;
  }

  void ensureSearchLocked(const SearchParams& params, bool useHumanEval) {
    if(search == nullptr || searchHasHumanEval != useHumanEval) {
      Rand seedRand;
      std::string randSeed = Global::uint64ToHexString(seedRand.nextUInt64());
      search = std::make_unique<Search>(
        params,
        nnEval.get(),
        useHumanEval ? humanEval.get() : nullptr,
        logger.get(),
        randSeed
      );
      searchHasHumanEval = useHumanEval;
    } else if(!(search->searchParams == params)) {
      search->setParams(params);
    }
  }
};

extern "C" {

KataGoEngine* katago_engine_create(
  const char* modelPath,
  const char* humanModelPath,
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
    if(humanModelPath != nullptr && humanModelPath[0] != '\0')
      engine->humanModelPath = humanModelPath;
    engine->numThreads = (numThreads > 0 && numThreads <= 8) ? numThreads : 2;
    engine->logger = std::make_unique<Logger>(nullptr, false, false, false, false);

    // Eagerly validate the fast bundled model (9x9 buffer; resizes on demand for 19x19).
    engine->ensureMainEvaluatorLocked(9);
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
    engine->humanEval.reset();
    engine->nnEval.reset();
  }
  delete engine;
}

bool katago_engine_prepare(
  KataGoEngine* engine,
  int32_t boardSize,
  bool needHumanModel,
  char* errorBuf,
  int32_t errorBufSize
) {
  if(engine == nullptr) {
    writeError(errorBuf, errorBufSize, "KataGo engine is null.");
    return false;
  }
  if(boardSize != 9 && boardSize != 19) {
    writeError(errorBuf, errorBufSize, "Unsupported board size (expected 9 or 19).");
    return false;
  }

  std::lock_guard<std::mutex> lock(engine->mutex);
  try {
    engine->ensureMainEvaluatorLocked(boardSize);
    engine->ensureHumanEvaluatorLocked(boardSize, needHumanModel);
    return true;
  } catch(const std::exception& e) {
    writeError(errorBuf, errorBufSize, e.what());
    return false;
  } catch(...) {
    writeError(errorBuf, errorBufSize, "Unknown error preparing KataGo.");
    return false;
  }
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

bool katago_is_valid_human_profile(const char* profile) {
  if(profile == nullptr || profile[0] == '\0')
    return false;
  try {
    SGFMetadata meta = SGFMetadata::getProfile(std::string(profile));
    return meta.initialized;
  } catch(...) {
    return false;
  }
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
  const KataGoStrengthConfig* config,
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
  if(config == nullptr) {
    writeError(errorBuf, errorBufSize, "KataGo strength config is null.");
    return out;
  }
  if(boardSize != 9 && boardSize != 19) {
    writeError(errorBuf, errorBufSize, "Unsupported board size (expected 9 or 19).");
    return out;
  }

  std::lock_guard<std::mutex> lock(engine->mutex);
  engine->shouldStop.store(false, std::memory_order_release);

  try {
    const bool useHumanSL = (config->mode == KATAGO_MODE_HUMAN_SL);
    engine->ensureMainEvaluatorLocked(boardSize);
    engine->ensureHumanEvaluatorLocked(boardSize, useHumanSL);

    ResignPolicy resignPolicy{-0.95, 5, 20.0, 35.0};
    SearchParams params;
    if(useHumanSL) {
      if(config->humanSLProfile == nullptr || config->humanSLProfile[0] == '\0')
        throw StringError("Human SL profile string is empty.");
      params = buildHumanSLParams(
        engine->numThreads,
        boardSize,
        std::string(config->humanSLProfile),
        resignPolicy
      );
    } else {
      params = buildSearchModeParams(
        engine->numThreads,
        boardSize,
        *config,
        resignPolicy
      );
    }

    engine->ensureSearchLocked(params, useHumanSL);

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

      const int minMoves = static_cast<int>(0.40 * boardSize * boardSize);
      const double minScoreDiff = (boardSize == 9) ? resignPolicy.minScoreDiff9 : resignPolicy.minScoreDiff19;
      if(historyCount >= minMoves && myWinLoss < resignPolicy.threshold && myLead <= -minScoreDiff) {
        engine->consecResignTurns += 1;
        if(engine->consecResignTurns >= resignPolicy.consecTurns) {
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
