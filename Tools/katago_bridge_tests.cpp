#include "KataGoBridge.h"

#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <thread>
#include <vector>

namespace {

double nowMs() {
  using namespace std::chrono;
  return duration<double, std::milli>(steady_clock::now().time_since_epoch()).count();
}

int gFailures = 0;

void check(const std::string& name, bool cond) {
  if(cond) {
    std::printf("PASS %s\n", name.c_str());
  } else {
    std::printf("FAIL %s\n", name.c_str());
    gFailures += 1;
  }
}

KataGoStrengthConfig makeSearchConfig(int32_t visits, double randomness, double maxTime) {
  KataGoStrengthConfig cfg;
  cfg.mode = KATAGO_MODE_SEARCH;
  cfg.maxVisits = visits;
  cfg.randomness = randomness;
  cfg.maxTimeSeconds = maxTime;
  cfg.humanSLProfile = nullptr;
  return cfg;
}

KataGoStrengthConfig makeHumanConfig(const char* profile) {
  KataGoStrengthConfig cfg;
  cfg.mode = KATAGO_MODE_HUMAN_SL;
  cfg.maxVisits = 24;
  cfg.randomness = 0.0;
  cfg.maxTimeSeconds = 3.5;
  cfg.humanSLProfile = profile;
  return cfg;
}

} // namespace

int main(int argc, char** argv) {
  const char* mainModelPath = (argc > 1)
    ? argv[1]
    : "GoBeginner/Resources/kata1-b6c96-s175395328-d26788732.txt.gz";
  const char* humanModelPath = (argc > 2)
    ? argv[2]
    : "GoBeginner/Resources/b18c384nbt-humanv0.bin.gz";

  char err[512] = {0};

  // 1. Validate EVERY human-style profile KataGo supports:
  //    rank_20k..9d (29), preaz_20k..9d (29), proyear_1800..2023 (224).
  {
    std::vector<std::string> ranks;
    for(int k = 20; k >= 1; --k) ranks.push_back(std::to_string(k) + "k");
    for(int d = 1; d <= 9; ++d) ranks.push_back(std::to_string(d) + "d");

    bool allModernOk = true;
    bool allPreazOk = true;
    for(const std::string& r : ranks) {
      if(!katago_is_valid_human_profile(("rank_" + r).c_str())) allModernOk = false;
      if(!katago_is_valid_human_profile(("preaz_" + r).c_str())) allPreazOk = false;
    }
    check("all 29 rank_20k..rank_9d profiles valid", allModernOk);
    check("all 29 preaz_20k..preaz_9d profiles valid", allPreazOk);

    bool allProYearsOk = true;
    for(int year = 1800; year <= 2023; ++year) {
      if(!katago_is_valid_human_profile(("proyear_" + std::to_string(year)).c_str())) {
        allProYearsOk = false;
        break;
      }
    }
    check("all 224 proyear_1800..proyear_2023 profiles valid", allProYearsOk);
    check("invalid profile rank_21k rejected", !katago_is_valid_human_profile("rank_21k"));
    check("invalid profile proyear_1799 rejected", !katago_is_valid_human_profile("proyear_1799"));
    check("invalid profile proyear_2024 rejected", !katago_is_valid_human_profile("proyear_2024"));
  }

  // 2. Missing model path returns NULL with error message.
  {
    KataGoEngine* bad = katago_engine_create("/nonexistent/model.txt.gz", nullptr, 2, err, sizeof(err));
    check("invalid model returns null", bad == nullptr);
    check("invalid model writes error", std::strlen(err) > 0);
  }

  // 3. Engine creation with both bundled models (human model loaded lazily).
  err[0] = '\0';
  double tLoad = nowMs();
  KataGoEngine* engine = katago_engine_create(mainModelPath, humanModelPath, 2, err, sizeof(err));
  double loadMs = nowMs() - tLoad;
  check("engine created from bundled models", engine != nullptr);
  if(!engine) {
    std::fprintf(stderr, "Init error: %s\n", err);
    return 1;
  }
  std::string modelName = katago_engine_model_name(engine);
  check("main model name populated (" + modelName + ")", modelName.find("b6c96") != std::string::npos);
  std::printf("INFO initial load (main only, lazy human) took %.1f ms\n", loadMs);

  // 4. Visits & randomness mode (presets + custom settings beyond the 4 presets) on 9x9 and 19x19.
  struct SearchCase {
    const char* name;
    int32_t visits;
    double randomness;
    double timeLimit;
  };
  const SearchCase searchCases[] = {
    {"preset-12k", 1, 1.00, 2.0},
    {"preset-8k", 1, 0.70, 2.0},
    {"preset-4k", 8, 0.45, 2.0},
    {"preset-1d", 48, 0.10, 2.0},
    {"custom-25v-35%", 25, 0.35, 1.5},
    {"custom-150v-0%", 150, 0.00, 4.0},
  };

  for(int boardSize : {9, 19}) {
    std::vector<KataGoHistoryMove> hist;
    if(boardSize == 9) {
      hist.push_back({1, 0, 4, 4});
    } else {
      hist.push_back({1, 0, 3, 3});
      hist.push_back({2, 0, 15, 15});
      hist.push_back({1, 0, 15, 3});
    }

    for(const SearchCase& sc : searchCases) {
      katago_engine_reset_game(engine);
      KataGoStrengthConfig cfg = makeSearchConfig(sc.visits, sc.randomness, sc.timeLimit);
      double t0 = nowMs();
      KataGoMoveResult r = katago_engine_choose_move(
        engine, boardSize, 7.5, 2, hist.data(), static_cast<int32_t>(hist.size()), &cfg, err, sizeof(err)
      );
      double elapsedMs = nowMs() - t0;
      bool validPlay = (r.kind == KATAGO_MOVE_PLAY && r.x >= 0 && r.x < boardSize && r.y >= 0 && r.y < boardSize);
      check(
        std::to_string(boardSize) + "x" + std::to_string(boardSize) + " " + sc.name + " legal move",
        validPlay
      );
      std::printf(
        "INFO %2dx%-2d %-15s -> (%2d,%2d) visits=%lld (%.1f ms)\n",
        boardSize, boardSize, sc.name, r.x, r.y, static_cast<long long>(r.visits), elapsedMs
      );
    }
  }

  // 5. Human SL profiles across rank_, preaz_, and proyear_ on both 9x9 and 19x19.
  const char* humanProfiles[] = {
    "rank_20k",
    "rank_12k",
    "rank_5k",
    "rank_1d",
    "rank_9d",
    "preaz_20k",
    "preaz_5k",
    "preaz_9d",
    "proyear_1800",
    "proyear_1850",
    "proyear_1980",
    "proyear_2023"
  };

  for(int boardSize : {9, 19}) {
    std::vector<KataGoHistoryMove> hist;
    if(boardSize == 9) {
      hist.push_back({1, 0, 4, 4});
    } else {
      hist.push_back({1, 0, 3, 3});
      hist.push_back({2, 0, 15, 15});
      hist.push_back({1, 0, 15, 3});
    }

    double tPrep = nowMs();
    bool prepped = katago_engine_prepare(engine, boardSize, true, err, sizeof(err));
    check(std::to_string(boardSize) + "x" + std::to_string(boardSize) + " prepare human model", prepped);
    std::printf("INFO %dx%d human model prepare took %.1f ms\n", boardSize, boardSize, nowMs() - tPrep);

    for(const char* prof : humanProfiles) {
      katago_engine_reset_game(engine);
      KataGoStrengthConfig cfg = makeHumanConfig(prof);
      double t0 = nowMs();
      KataGoMoveResult r = katago_engine_choose_move(
        engine, boardSize, 7.5, 2, hist.data(), static_cast<int32_t>(hist.size()), &cfg, err, sizeof(err)
      );
      double elapsedMs = nowMs() - t0;
      bool validPlay = (r.kind == KATAGO_MOVE_PLAY && r.x >= 0 && r.x < boardSize && r.y >= 0 && r.y < boardSize);
      check(
        std::to_string(boardSize) + "x" + std::to_string(boardSize) + " " + prof + " legal move",
        validPlay
      );
      std::printf(
        "INFO %2dx%-2d %-13s -> (%2d,%2d) visits=%lld (%.1f ms)\n",
        boardSize, boardSize, prof, r.x, r.y, static_cast<long long>(r.visits), elapsedMs
      );
    }
  }

  // 6. Full 9x9 game using Human SL profiles (rank_10k vs preaz_3d) completes cleanly.
  {
    katago_engine_prepare(engine, 9, true, err, sizeof(err));
    katago_engine_reset_game(engine);
    std::vector<KataGoHistoryMove> hist;
    int passes = 0;
    bool errored = false;
    bool ended = false;
    for(int ply = 0; ply < 180; ++ply) {
      int32_t toPlay = (ply % 2 == 0) ? 1 : 2;
      KataGoStrengthConfig cfg = makeHumanConfig(toPlay == 1 ? "rank_10k" : "preaz_3d");
      KataGoMoveResult r = katago_engine_choose_move(
        engine, 9, 7.5, toPlay, hist.data(), static_cast<int32_t>(hist.size()), &cfg, err, sizeof(err)
      );
      if(r.kind == KATAGO_MOVE_ERROR) {
        errored = true;
        break;
      }
      if(r.kind == KATAGO_MOVE_RESIGN) {
        ended = true;
        break;
      }
      if(r.kind == KATAGO_MOVE_PASS) {
        hist.push_back({toPlay, 1, -1, -1});
        passes += 1;
        if(passes >= 2) {
          ended = true;
          break;
        }
      } else {
        hist.push_back({toPlay, 0, r.x, r.y});
        passes = 0;
      }
    }
    check("full 9x9 Human SL game has no errors", !errored);
    check("full 9x9 Human SL game finishes cleanly", ended);
    std::printf("INFO full 9x9 Human SL game finished in %zu plies\n", hist.size());
  }

  // 7. Switching back to Visits & randomness releases the human model and works cleanly.
  {
    bool released = katago_engine_prepare(engine, 19, false, err, sizeof(err));
    check("release human model on switch to search mode", released);
    std::vector<KataGoHistoryMove> hist = {{1, 0, 3, 3}, {2, 0, 15, 15}, {1, 0, 15, 3}};
    KataGoStrengthConfig cfg = makeSearchConfig(64, 0.0, 2.0);
    KataGoMoveResult r;
    std::thread worker([&]() {
      r = katago_engine_choose_move(
        engine, 19, 7.5, 2, hist.data(), static_cast<int32_t>(hist.size()), &cfg, err, sizeof(err)
      );
    });
    std::this_thread::sleep_for(std::chrono::milliseconds(15));
    katago_engine_cancel(engine);
    worker.join();
    check("cancel returns cleanly without error", r.kind != KATAGO_MOVE_ERROR);
  }

  katago_engine_destroy(engine);

  if(gFailures > 0) {
    std::printf("%d failure(s)\n", gFailures);
    return 1;
  }
  std::printf("All KataGo bridge tests passed.\n");
  return 0;
}
