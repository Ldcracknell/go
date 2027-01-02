cmake_minimum_required(VERSION 3.22)
project(GoBeginnerWeb CXX)

if(NOT EMSCRIPTEN)
    message(FATAL_ERROR "Configure this project with emcmake. See web/build.sh.")
endif()

set(REPO_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../..")
set(THIRD_PARTY "${REPO_ROOT}/ThirdParty")

# Threads, because KataGo evaluates networks on its own. Eigen has no WebAssembly SIMD of its own,
# but Emscripten translates its SSE code.
add_compile_options(-O3 -pthread -fwasm-exceptions -msimd128 -msse4.2)
# Memory growth only slows JavaScript that touches WebAssembly memory, which here is next to nothing.
add_link_options(-O3 -pthread -fwasm-exceptions -Wno-pthreads-mem-growth)

# The same sources and settings as the iOS and Android builds.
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
target_compile_options(katago PRIVATE
    -sUSE_ZLIB=1
    # Several KataGo files need BYTE_ORDER, which musl's <sys/types.h> does not provide.
    -include endian.h
    # Keeps Eigen off its x86 assembly workarounds, which are for GCC before 6.3 in one file and for
    # GCC 6.0 and later in another. Eigen compares major * 10 + minor in the first, so 5.13 avoids both.
    -fgnuc-version=5.13
    -Wno-deprecated-literal-operator)
target_include_directories(katago
    PUBLIC "${THIRD_PARTY}/katago-bridge"
    PRIVATE
        "${CMAKE_CURRENT_SOURCE_DIR}/compat"
        "${THIRD_PARTY}/katago"
        "${THIRD_PARTY}/katago/external"
        "${THIRD_PARTY}/katago/external/filesystem-1.5.8/include"
        "${THIRD_PARTY}/katago/external/nlohmann_json"
        "${THIRD_PARTY}/eigen")
target_link_options(katago PUBLIC
    -sUSE_ZLIB=1
    -sALLOW_MEMORY_GROWTH=1
    -sINITIAL_MEMORY=256MB
    -sMAXIMUM_MEMORY=4GB
    -sMALLOC=mimalloc
    -sSTACK_SIZE=2MB
    # Started up front, since a thread can't be created while the code that needs it is blocking.
    -sPTHREAD_POOL_SIZE=12)

add_executable(engine katago_web.cpp)
set_target_properties(engine PROPERTIES
    OUTPUT_NAME katago
    SUFFIX .mjs
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/../engine")
target_link_libraries(engine PRIVATE katago)
target_link_options(engine PRIVATE
    --no-entry
    -sENVIRONMENT=worker,node # Node is for the tests.
    -sMODULARIZE=1
    -sEXPORT_ES6=1
    -sFORCE_FILESYSTEM=1
    -sEXPORTED_FUNCTIONS=_free
    -sEXPORTED_RUNTIME_METHODS=FS,ccall)

# Not part of the app. Runs the shared bridge tests in Node, from the repository root.
add_executable(katago_bridge_tests EXCLUDE_FROM_ALL "${REPO_ROOT}/Tools/katago_bridge_tests.cpp")
target_link_libraries(katago_bridge_tests PRIVATE katago)
target_link_options(katago_bridge_tests PRIVATE
    -sENVIRONMENT=node,worker
    -sNODERAWFS=1
    -sPROXY_TO_PTHREAD=1
    -sEXIT_RUNTIME=1)
