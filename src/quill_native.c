#include <stdint.h>
#include <unistd.h>
#include <time.h>
#include <fcntl.h>
#include <sys/stat.h>

typedef struct { const uint8_t *data; int64_t len; } q_slice;
int32_t quill_isatty(int32_t fd) { return isatty(fd); }
int64_t quill_utc_offset_s(int64_t epoch_s) { time_t t = (time_t)epoch_s; struct tm lt; localtime_r(&t, &lt); return (int64_t)lt.tm_gmtoff; }
int32_t quill_open_append(q_slice path) { char b[1024]; int64_t n = path.len < 1023 ? path.len : 1023; for (int64_t i = 0; i < n; i++) b[i] = (char)path.data[i]; b[n] = 0; return open(b, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC, 0644); }
int64_t quill_write(int32_t fd, q_slice s) { int64_t off = 0; while (off < s.len) { ssize_t w = write(fd, s.data + off, (size_t)(s.len - off)); if (w <= 0) return -1; off += w; } return off; }
int32_t quill_close(int32_t fd) { return close(fd); }
int64_t quill_file_size(int32_t fd) { struct stat st; return fstat(fd, &st) == 0 ? (int64_t)st.st_size : -1; }
int64_t quill_min_level(void) { return 0; }
