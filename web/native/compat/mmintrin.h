// Eigen includes <mmintrin.h> with its SSE headers but uses nothing from it. Emscripten does not
// provide MMX, and without this file the include finds Clang's x86-only header and fails.
#pragma once
