#include <emscripten/em_asm.h>
#include <emscripten/emscripten.h>

#include <atomic>
#include <cstring>
#include <string>
#include <thread>
#include <utility>
#include <vector>

#include "KataGoBridge.h"

// JavaScript interface to the C bridge shared with the iOS and Android apps. See js/engine.js.
//
// Each request runs on its own thread and ends with a call to Module.onReply, so the JavaScript side
// never blocks and can cancel a search. The caller must wait for one reply before the next request.

namespace {

constexpr int32_t kErrorSize = 512;

std::atomic<KataGoEngine*> gEngine{nullptr};
std::atomic<bool> gCancelled{false};

struct Reply {
  std::string error;
  int32_t kind = KATAGO_MOVE_ERROR;
  int32_t x = -1;
  int32_t y = -1;
};

// Empty on success.
std::string ensureEngine(const std::string& model, const std::string& humanModel, int32_t threads) {
  if(gEngine.load() != nullptr)
    return std::string();
  char error[kErrorSize] = {0};
  KataGoEngine* engine = katago_engine_create(model.c_str(), humanModel.c_str(), threads, error, kErrorSize);
  gEngine.store(engine);
  if(engine != nullptr)
    return std::string();
  return error[0] != '\0' ? error : "Failed to initialize KataGo engine.";
}

void send(const Reply& reply) {
  // The call is queued, so it needs its own copy of the text. JavaScript frees it.
  MAIN_THREAD_ASYNC_EM_ASM(
    {
      const error = UTF8ToString($0);
      _free($0);
      Module["onReply"]({error, kind: $1, x: $2, y: $3});
    },
    strdup(reply.error.c_str()),
    reply.kind,
    reply.x,
    reply.y
  );
}

template <typename Work>
void run(Work work) {
  std::thread([work = std::move(work)]() { send(work()); }).detach();
}

} // namespace

extern "C" {

EMSCRIPTEN_KEEPALIVE void web_start_game(
  const char* model, const char* humanModel, int32_t threads, int32_t boardSize, bool needHumanModel
) {
  run([model = std::string(model), humanModel = std::string(humanModel), threads, boardSize, needHumanModel]() {
    Reply reply;
    reply.error = ensureEngine(model, humanModel, threads);
    if(!reply.error.empty())
      return reply;
    char error[kErrorSize] = {0};
    if(!katago_engine_prepare(gEngine.load(), boardSize, needHumanModel, error, kErrorSize))
      reply.error = error[0] != '\0' ? error : "Failed to prepare KataGo engine.";
    else
      katago_engine_reset_game(gEngine.load());
    return reply;
  });
}

// `history` holds color, isPass, x and y for each move. A null `humanProfile` selects plain search,
// which is the only mode that uses the visits, randomness and time arguments.
EMSCRIPTEN_KEEPALIVE void web_choose_move(
  const char* model,
  const char* humanModel,
  int32_t threads,
  int32_t boardSize,
  double komi,
  int32_t toPlay,
  const int32_t* history,
  int32_t historyCount,
  int32_t maxVisits,
  double randomness,
  double maxTimeSeconds,
  const char* humanProfile
) {
  gCancelled.store(false, std::memory_order_release);
  std::vector<KataGoHistoryMove> moves;
  moves.reserve(historyCount > 0 ? static_cast<size_t>(historyCount) : 0);
  for(int32_t i = 0; i < historyCount; i++)
    moves.push_back({history[4 * i], history[4 * i + 1], history[4 * i + 2], history[4 * i + 3]});

  const bool human = humanProfile != nullptr;
  run([
    model = std::string(model),
    humanModel = std::string(humanModel),
    threads,
    boardSize,
    komi,
    toPlay,
    moves = std::move(moves),
    maxVisits,
    randomness,
    maxTimeSeconds,
    human,
    profile = std::string(human ? humanProfile : "")
  ]() {
    if(gCancelled.load(std::memory_order_acquire))
      return Reply{std::string(), KATAGO_MOVE_PASS, -1, -1};

    Reply initReply;
    initReply.error = ensureEngine(model, humanModel, threads);
    if(!initReply.error.empty())
      return initReply;

    if(gCancelled.load(std::memory_order_acquire))
      return Reply{std::string(), KATAGO_MOVE_PASS, -1, -1};

    KataGoStrengthConfig config;
    config.mode = human ? KATAGO_MODE_HUMAN_SL : KATAGO_MODE_SEARCH;
    config.maxVisits = maxVisits;
    config.randomness = randomness;
    config.maxTimeSeconds = maxTimeSeconds;
    config.humanSLProfile = human ? profile.c_str() : nullptr;

    char error[kErrorSize] = {0};
    const KataGoMoveResult result = katago_engine_choose_move(
      gEngine.load(std::memory_order_acquire),
      boardSize,
      komi,
      toPlay,
      moves.data(),
      static_cast<int32_t>(moves.size()),
      &config,
      error,
      kErrorSize
    );
    Reply reply{std::string(), static_cast<int32_t>(result.kind), result.x, result.y};
    if(result.kind == KATAGO_MOVE_ERROR)
      reply.error = error[0] != '\0' ? error : "KataGo failed to choose a move.";
    return reply;
  });
}

EMSCRIPTEN_KEEPALIVE void web_cancel() {
  gCancelled.store(true, std::memory_order_release);
  katago_engine_cancel(gEngine.load(std::memory_order_acquire));
}

} // extern "C"
