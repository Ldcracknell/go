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

} // namespace

int main(int argc, char** argv) {
  const char* modelPath = (argc > 1)
    ? argv[1]
    : "GoBeginner/Resources/kata1-b6c96-s175395328-d26788732.txt.gz";

  char err[512] = {0};

  // 1. Missing model path returns NULL with error message.
  {
    KataGoEngine* bad = katago_engine_create("/nonexistent/katago-model.txt.gz", 2, err, sizeof(err));
    check("invalid model returns null", bad == nullptr);
    check("invalid model writes error", std::strlen(err) > 0);
  }

  // 2. Bundled model loads cleanly.
  err[0] = '\0';
  double tLoad = nowMs();
  KataGoEngine* engine = katago_engine_create(modelPath, 2, err, sizeof(err));
  double loadMs = nowMs() - tLoad;
  check("engine created from bundled model", engine != nullptr);
  if(!engine) {
    std::fprintf(stderr, "Init error: %s\n", err);
    return 1;
  }
  std::string modelName = katago_engine_model_name(engine);
  check("model name populated (" + modelName + ")", modelName.find("b6c96") != std::string::npos);
  std::printf("INFO model load took %.1f ms\n", loadMs);

  const KataGoSkillLevel levels[4] = {
    KATAGO_LEVEL_12K,
    KATAGO_LEVEL_8K,
    KATAGO_LEVEL_4K,
    KATAGO_LEVEL_1D
  };
  const char* levelNames[4] = {"12k", "8k", "4k", "1d"};

  // 3. Opening moves on 9x9 and 19x19 across all 4 levels.
  for(int boardSize : {9, 19}) {
    std::vector<KataGoHistoryMove> hist;
    if(boardSize == 9) {
      hist.push_back({1, 0, 4, 4});
    } else {
      hist.push_back({1, 0, 3, 3});
      hist.push_back({2, 0, 15, 15});
      hist.push_back({1, 0, 15, 3});
    }

    for(int i = 0; i < 4; ++i) {
      katago_engine_reset_game(engine);
      err[0] = '\0';
      double t0 = nowMs();
      KataGoMoveResult r = katago_engine_choose_move(
        engine, boardSize, 7.5, 2, hist.data(), static_cast<int32_t>(hist.size()), levels[i], err, sizeof(err)
      );
      double elapsedMs = nowMs() - t0;
      bool validPlay = (r.kind == KATAGO_MOVE_PLAY && r.x >= 0 && r.x < boardSize && r.y >= 0 && r.y < boardSize);
      check(
        std::to_string(boardSize) + "x" + std::to_string(boardSize) + " " + levelNames[i] + " legal move",
        validPlay
      );
      check(
        std::to_string(boardSize) + "x" + std::to_string(boardSize) + " " + levelNames[i] + " under 2s",
        elapsedMs < 2000.0
      );
      std::printf(
        "INFO %2dx%-2d %-3s -> (%2d,%2d) visits=%lld wr=%.3f lead=%.1f (%.1f ms)\n",
        boardSize, boardSize, levelNames[i], r.x, r.y,
        static_cast<long long>(r.visits), r.winrateForPlayer, r.scoreLeadForPlayer, elapsedMs
      );
    }
  }

  // 4. Empty history (Black move 1) works cleanly on 9x9.
  {
    katago_engine_reset_game(engine);
    KataGoMoveResult r = katago_engine_choose_move(
      engine, 9, 7.5, 1, nullptr, 0, KATAGO_LEVEL_4K, err, sizeof(err)
    );
    check("empty 9x9 black opening legal", r.kind == KATAGO_MOVE_PLAY && r.x >= 0 && r.x < 9 && r.y >= 0 && r.y < 9);
  }

  // 5. Full 9x9 game via the exact C bridge completes cleanly without errors.
  {
    katago_engine_reset_game(engine);
    std::vector<KataGoHistoryMove> hist;
    int passes = 0;
    bool errored = false;
    bool ended = false;
    for(int ply = 0; ply < 180; ++ply) {
      int32_t toPlay = (ply % 2 == 0) ? 1 : 2;
      KataGoSkillLevel lvl = (toPlay == 1) ? KATAGO_LEVEL_8K : KATAGO_LEVEL_1D;
      KataGoMoveResult r = katago_engine_choose_move(
        engine, 9, 7.5, toPlay, hist.data(), static_cast<int32_t>(hist.size()), lvl, err, sizeof(err)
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
    check("full 9x9 bridge game has no errors", !errored);
    check("full 9x9 bridge game finishes cleanly", ended);
    std::printf("INFO full 9x9 bridge game finished in %zu plies\n", hist.size());
  }

  // 6. Cancellation stops an in-progress search cleanly without crashing.
  {
    katago_engine_reset_game(engine);
    std::vector<KataGoHistoryMove> hist = {{1, 0, 3, 3}, {2, 0, 15, 15}, {1, 0, 15, 3}};
    KataGoMoveResult r;
    std::thread worker([&]() {
      r = katago_engine_choose_move(
        engine, 19, 7.5, 2, hist.data(), static_cast<int32_t>(hist.size()), KATAGO_LEVEL_1D, err, sizeof(err)
      );
    });
    std::this_thread::sleep_for(std::chrono::milliseconds(10));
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
