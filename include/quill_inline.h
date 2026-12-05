#ifndef QUILL_MIN_LEVEL
#define QUILL_MIN_LEVEL 0
#endif
static inline int64_t quill_min_level(void) { return QUILL_MIN_LEVEL; }
#ifdef __TINYC__
static inline int32_t quill_jit(void) { return 1; }
#else
static inline int32_t quill_jit(void) { return 0; }
#endif
