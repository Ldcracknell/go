#ifndef KATAGO_BRIDGE_H
#define KATAGO_BRIDGE_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct KataGoEngine KataGoEngine;

typedef enum {
    KATAGO_MODE_SEARCH = 0,
    KATAGO_MODE_HUMAN_SL = 1
} KataGoPlayMode;

typedef enum {
    KATAGO_MOVE_PLAY = 0,
    KATAGO_MOVE_PASS = 1,
    KATAGO_MOVE_RESIGN = 2,
    KATAGO_MOVE_ERROR = 3
} KataGoMoveKind;

typedef struct {
    KataGoPlayMode mode;
    // Used when mode == KATAGO_MODE_SEARCH:
    int32_t maxVisits;      // Clamped to 1..200
    double randomness;      // Clamped to 0.0 (deterministic) .. 1.0 (very random)
    double maxTimeSeconds;  // Clamped to 0.5 .. 10.0
    // Used when mode == KATAGO_MODE_HUMAN_SL:
    // e.g. "rank_20k".."rank_9d", "preaz_20k".."preaz_9d", "proyear_1800".."proyear_2023"
    const char* humanSLProfile;
} KataGoStrengthConfig;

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

// Create a reusable KataGo engine handle backed by the Eigen CPU backend.
// `humanModelPath` is optional and loaded lazily only when KATAGO_MODE_HUMAN_SL is used.
// `numThreads <= 0` defaults to 2 threads (tuned for iPhone 14's 2 performance cores).
KataGoEngine* katago_engine_create(
    const char* modelPath,
    const char* humanModelPath,
    int32_t numThreads,
    char* errorBuf,
    int32_t errorBufSize
);

// Destroy an engine handle and release all KataGo / Eigen resources.
void katago_engine_destroy(KataGoEngine* engine);

// Pre-warm evaluators for `boardSize` (9 or 19). If `needHumanModel` is false,
// any previously loaded human SL evaluator is released to save RAM on mobile devices.
bool katago_engine_prepare(
    KataGoEngine* engine,
    int32_t boardSize,
    bool needHumanModel,
    char* errorBuf,
    int32_t errorBufSize
);

// Signal any in-progress search on this engine to stop as soon as possible.
void katago_engine_cancel(KataGoEngine* engine);

// Clear per-game state (search tree and consecutive resignation counter).
void katago_engine_reset_game(KataGoEngine* engine);

// Choose KataGo's next move for the given position and strength configuration.
// `history` contains all moves played from an empty board of size `boardSize` (9 or 19).
// `toPlay` is 1 for black, 2 for white.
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
);

// Validate whether a human SL profile string is recognized by KataGo.
bool katago_is_valid_human_profile(const char* profile);

// Return the loaded main neural network's internal name, or "" if not yet initialized.
const char* katago_engine_model_name(const KataGoEngine* engine);

#ifdef __cplusplus
}
#endif

#endif // KATAGO_BRIDGE_H
