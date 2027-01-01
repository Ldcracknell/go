#ifndef KATAGO_BRIDGE_H
#define KATAGO_BRIDGE_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct KataGoEngine KataGoEngine;

typedef enum {
    KATAGO_LEVEL_12K = 0,
    KATAGO_LEVEL_8K = 1,
    KATAGO_LEVEL_4K = 2,
    KATAGO_LEVEL_1D = 3
} KataGoSkillLevel;

typedef enum {
    KATAGO_MOVE_PLAY = 0,
    KATAGO_MOVE_PASS = 1,
    KATAGO_MOVE_RESIGN = 2,
    KATAGO_MOVE_ERROR = 3
} KataGoMoveKind;

typedef struct {
    int32_t color;  // 1 = black, 2 = white
    int32_t isPass; // 1 = pass, 0 = play at (x, y)
    int32_t x;      // 0..boardSize-1
    int32_t y;      // 0..boardSize-1
} KataGoHistoryMove;

typedef struct {
    KataGoMoveKind kind;
    int32_t x;
    int32_t y;
    int64_t visits;
    double winrateForPlayer;
    double scoreLeadForPlayer;
} KataGoMoveResult;

// Create a reusable KataGo engine instance backed by the Eigen CPU backend.
// `numThreads <= 0` defaults to 2 threads (tuned for iPhone 14's 2 performance cores).
// Returns NULL on error and writes a null-terminated message into `errorBuf` if provided.
KataGoEngine* katago_engine_create(
    const char* modelPath,
    int32_t numThreads,
    char* errorBuf,
    int32_t errorBufSize
);

// Destroy an engine instance and release all KataGo / Eigen resources.
void katago_engine_destroy(KataGoEngine* engine);

// Signal any in-progress search on this engine to stop as soon as possible.
void katago_engine_cancel(KataGoEngine* engine);

// Clear per-game state (search tree and consecutive resignation counter).
void katago_engine_reset_game(KataGoEngine* engine);

// Choose KataGo's next move for the given position and skill level.
// `history` contains all moves played from an empty board of size `boardSize` (9 or 19).
// `toPlay` is 1 for black, 2 for white.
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
);

// Return the loaded neural network's internal name, or "" if not yet initialized.
const char* katago_engine_model_name(const KataGoEngine* engine);

#ifdef __cplusplus
}
#endif

#endif // KATAGO_BRIDGE_H
