#include <jni.h>

#include <string>
#include <vector>

#include "KataGoBridge.h"

// JNI glue between KataGoNative.kt and the C bridge shared with the iOS app.

namespace {

constexpr int32_t kErrorSize = 512;
constexpr jsize kIntsPerMove = 4;  // color, isPass, x, y

KataGoEngine* toEngine(jlong handle) {
  return reinterpret_cast<KataGoEngine*>(handle);
}

std::string toString(JNIEnv* env, jstring value) {
  if(value == nullptr)
    return std::string();
  const char* chars = env->GetStringUTFChars(value, nullptr);
  if(chars == nullptr)
    return std::string();
  std::string out(chars);
  env->ReleaseStringUTFChars(value, chars);
  return out;
}

void throwError(JNIEnv* env, const char* message, const char* fallback) {
  jclass cls = env->FindClass("java/lang/IllegalStateException");
  if(cls != nullptr)
    env->ThrowNew(cls, message[0] != '\0' ? message : fallback);
}

} // namespace

extern "C" {

JNIEXPORT jlong JNICALL
Java_local_liams_go_beginner_ai_KataGoNative_create(
  JNIEnv* env, jobject, jstring modelPath, jstring humanModelPath, jint threads
) {
  const std::string model = toString(env, modelPath);
  const std::string human = toString(env, humanModelPath);
  char error[kErrorSize] = {0};
  KataGoEngine* engine = katago_engine_create(model.c_str(), human.c_str(), threads, error, kErrorSize);
  if(engine == nullptr)
    throwError(env, error, "Failed to initialize KataGo engine.");
  return reinterpret_cast<jlong>(engine);
}

JNIEXPORT void JNICALL
Java_local_liams_go_beginner_ai_KataGoNative_prepare(
  JNIEnv* env, jobject, jlong handle, jint boardSize, jboolean needHumanModel
) {
  char error[kErrorSize] = {0};
  if(!katago_engine_prepare(toEngine(handle), boardSize, needHumanModel == JNI_TRUE, error, kErrorSize))
    throwError(env, error, "Failed to prepare KataGo engine.");
}

JNIEXPORT void JNICALL
Java_local_liams_go_beginner_ai_KataGoNative_resetGame(JNIEnv*, jobject, jlong handle) {
  katago_engine_reset_game(toEngine(handle));
}

JNIEXPORT void JNICALL
Java_local_liams_go_beginner_ai_KataGoNative_cancel(JNIEnv*, jobject, jlong handle) {
  katago_engine_cancel(toEngine(handle));
}

// Returns {kind, x, y}.
JNIEXPORT jintArray JNICALL
Java_local_liams_go_beginner_ai_KataGoNative_chooseMove(
  JNIEnv* env,
  jobject,
  jlong handle,
  jint boardSize,
  jdouble komi,
  jint toPlay,
  jintArray history,
  jint maxVisits,
  jdouble randomness,
  jdouble maxTimeSeconds,
  jstring humanProfile
) {
  const jsize length = env->GetArrayLength(history);
  std::vector<jint> raw(static_cast<size_t>(length));
  if(length > 0)
    env->GetIntArrayRegion(history, 0, length, raw.data());

  std::vector<KataGoHistoryMove> moves;
  moves.reserve(raw.size() / kIntsPerMove);
  for(size_t i = 0; i + kIntsPerMove <= raw.size(); i += kIntsPerMove)
    moves.push_back({raw[i], raw[i + 1], raw[i + 2], raw[i + 3]});

  const std::string profile = toString(env, humanProfile);
  KataGoStrengthConfig config;
  config.mode = humanProfile != nullptr ? KATAGO_MODE_HUMAN_SL : KATAGO_MODE_SEARCH;
  config.maxVisits = maxVisits;
  config.randomness = randomness;
  config.maxTimeSeconds = maxTimeSeconds;
  config.humanSLProfile = humanProfile != nullptr ? profile.c_str() : nullptr;

  char error[kErrorSize] = {0};
  const KataGoMoveResult result = katago_engine_choose_move(
    toEngine(handle),
    boardSize,
    komi,
    toPlay,
    moves.data(),
    static_cast<int32_t>(moves.size()),
    &config,
    error,
    kErrorSize
  );
  if(result.kind == KATAGO_MOVE_ERROR) {
    throwError(env, error, "KataGo failed to choose a move.");
    return nullptr;
  }

  const jint values[3] = {static_cast<jint>(result.kind), result.x, result.y};
  jintArray out = env->NewIntArray(3);
  if(out != nullptr)
    env->SetIntArrayRegion(out, 0, 3, values);
  return out;
}

} // extern "C"
