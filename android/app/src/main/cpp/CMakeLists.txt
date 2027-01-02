cmake_minimum_required(VERSION 3.22.1)
project(GoBeginner CXX)

set(REPO_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../../../../..")
set(THIRD_PARTY "${REPO_ROOT}/ThirdParty")

# The same sources and settings as the iOS KataGoEngine target.
file(GLOB_RECURSE KATAGO_SOURCES CONFIGURE_DEPENDS "${THIRD_PARTY}/katago/*.cpp")

add_library(katago STATIC
    ${KATAGO_SOURCES}
    "${THIRD_PARTY}/katago-bridge/KataGoBridge.cpp")
target_compile_features(katago PUBLIC cxx_std_17)
target_compile_definitions(katago PRIVATE
    USE_EIGEN_BACKEND=1
    NO_GIT_REVISION=1
    NO_LIBZIP=1
    NDEBUG=1)
# Always optimize: KataGo is unusably slow at -O0, even for debugging the app around it.
target_compile_options(katago PRIVATE
    -O3
    -fvisibility=hidden
    # Several KataGo files need BYTE_ORDER, which Android's <sys/types.h> does not provide.
    -include endian.h
    -Wno-deprecated-literal-operator)
target_include_directories(katago
    PUBLIC "${THIRD_PARTY}/katago-bridge"
    PRIVATE
        "${THIRD_PARTY}/katago"
        "${THIRD_PARTY}/katago/external"
        "${THIRD_PARTY}/katago/external/filesystem-1.5.8/include"
        "${THIRD_PARTY}/katago/external/nlohmann_json"
        "${THIRD_PARTY}/eigen")
target_link_libraries(katago PUBLIC z)

add_library(gobeginner SHARED katago_jni.cpp)
target_link_libraries(gobeginner PRIVATE katago)

# Not part of the app. Build this target to run the shared bridge tests on a device with adb.
add_executable(katago_bridge_tests EXCLUDE_FROM_ALL "${REPO_ROOT}/Tools/katago_bridge_tests.cpp")
target_link_libraries(katago_bridge_tests PRIVATE katago)
