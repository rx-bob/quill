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

#include <pthread.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <errno.h>

#define QUILL_QUEUE_CAPACITY 8192
#define QUILL_LINE_CAPACITY 4096

typedef struct { size_t len, split; int64_t day; uint8_t *large; uint8_t bytes[QUILL_LINE_CAPACITY]; } q_record;
typedef struct {
    pthread_mutex_t mutex;
    pthread_cond_t available, space;
    pthread_t thread;
    q_record *records;
    size_t read, count;
    int closing, fd;
    int64_t dropped;
    int synchronous, rotating, daily, day_valid, keep;
    int64_t max_bytes, bytes, last_day;
    char path[1024];
} q_sink;

static void quill_rotate(q_sink *s) {
    char from[1056], to[1056];
    snprintf(to, sizeof(to), "%s.%d", s->path, s->keep);
    unlink(to);
    for (int i = s->keep - 1; i >= 1; --i) {
        snprintf(from, sizeof(from), "%s.%d", s->path, i);
        snprintf(to, sizeof(to), "%s.%d", s->path, i + 1);
        rename(from, to);
    }
    snprintf(to, sizeof(to), "%s.1", s->path);
    if (rename(s->path, to) != 0) return;
    int fd = open(s->path, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC, 0644);
    if (fd < 0) {
        /* Continue writing the renamed file; never discard queued records. */
        rename(to, s->path);
        return;
    }
    close(s->fd);
    s->fd = fd;
    s->bytes = 0;
}
static void quill_sink_write(q_sink *s, const uint8_t *data, size_t len, int64_t day, size_t split) {
    size_t off = 0;
    while (off < len) {
        size_t n = off == 0 && split > 0 && split < len ? split : len - off;
        if (s->rotating) {
            if ((s->max_bytes > 0 && s->bytes > 0 && s->bytes + (int64_t)n > s->max_bytes) ||
                (s->daily && s->day_valid && day != s->last_day)) quill_rotate(s);
            s->last_day = day;
            s->day_valid = 1;
        }
        if (quill_write(s->fd, (q_slice){data + off, (int64_t)n}) >= 0 && s->rotating) s->bytes += (int64_t)n;
        off += n;
    }
}

static void *quill_sink_worker(void *arg) {
    q_sink *s = arg;
    uint8_t line[QUILL_LINE_CAPACITY];
    for (;;) {
        pthread_mutex_lock(&s->mutex);
        while (!s->count && !s->closing) pthread_cond_wait(&s->available, &s->mutex);
        if (!s->count && s->closing) { pthread_mutex_unlock(&s->mutex); break; }
        q_record *r = &s->records[s->read];
        size_t len = r->len;
        int64_t day = r->day;
        size_t split = r->split;
        uint8_t *payload = r->large;
        if (!payload) { memcpy(line, r->bytes, len); payload = line; }
        r->large = NULL;
        s->read = (s->read + 1) % QUILL_QUEUE_CAPACITY;
        --s->count;
        pthread_cond_signal(&s->space);
        pthread_mutex_unlock(&s->mutex);
        quill_sink_write(s, payload, len, day, split);
        if (payload != line) free(payload);
    }
    return NULL;
}

int32_t quill_jit(void) { return 0; }
static q_sink *quill_sink_create(int32_t fd, int synchronous) {
    q_sink *s = calloc(1, sizeof(*s));
    if (!s) return NULL;
    s->records = synchronous ? NULL : calloc(QUILL_QUEUE_CAPACITY, sizeof(q_record));
    if (!synchronous && !s->records) { free(s); return NULL; }
    s->fd = fd;
    s->synchronous = synchronous;
    if (pthread_mutex_init(&s->mutex, NULL)) { free(s->records); free(s); return 0; }
    if (pthread_cond_init(&s->available, NULL)) { pthread_mutex_destroy(&s->mutex); free(s->records); free(s); return 0; }
    if (pthread_cond_init(&s->space, NULL)) { pthread_cond_destroy(&s->available); pthread_mutex_destroy(&s->mutex); free(s->records); free(s); return 0; }
    if (!synchronous && pthread_create(&s->thread, NULL, quill_sink_worker, s)) {
        pthread_cond_destroy(&s->space); pthread_cond_destroy(&s->available); pthread_mutex_destroy(&s->mutex); free(s->records); free(s); return 0;
    }
    return s;
}
int64_t quill_sink_open(int32_t fd) {
    return (int64_t)(intptr_t)quill_sink_create(fd, 0);
}
int64_t quill_sink_open_rotating(int32_t fd, q_slice path, int64_t max_bytes, int32_t keep, int32_t daily, int32_t synchronous) {
    if (path.len <= 0 || path.len >= 1024) return 0;
    q_sink *s = quill_sink_create(fd, synchronous);
    if (!s) return 0;
    memcpy(s->path, path.data, (size_t)path.len);
    s->path[path.len] = 0;
    s->rotating = 1;
    s->max_bytes = max_bytes;
    s->keep = keep < 1 ? 1 : keep;
    s->daily = daily;
    s->bytes = quill_file_size(fd);
    if (s->bytes < 0) s->bytes = 0;
    return (int64_t)(intptr_t)s;
}
int64_t quill_sink_take_drops(int64_t handle) {
    q_sink *s = (q_sink *)(intptr_t)handle;
    pthread_mutex_lock(&s->mutex);
    int64_t n = s->dropped;
    s->dropped = 0;
    pthread_mutex_unlock(&s->mutex);
    return n;
}
static int32_t quill_sink_enqueue(q_sink *s, q_slice data, int64_t claimed, int blocking, int64_t day, int64_t split) {
    if (data.len < 0) return 0;
    pthread_mutex_lock(&s->mutex);
    if (s->synchronous) {
        quill_sink_write(s, data.data, (size_t)data.len, day, (size_t)split);
        pthread_mutex_unlock(&s->mutex);
        return 1;
    }
    while (blocking && !s->closing && s->count == QUILL_QUEUE_CAPACITY)
        pthread_cond_wait(&s->space, &s->mutex);
    if (s->closing || s->count == QUILL_QUEUE_CAPACITY) {
        s->dropped += claimed + (blocking ? 0 : 1);
        pthread_mutex_unlock(&s->mutex);
        return 0;
    }
    uint8_t *large = NULL;
    if (data.len > QUILL_LINE_CAPACITY) {
        large = malloc((size_t)data.len);
        if (!large) {
            s->dropped += claimed + (blocking ? 0 : 1);
            pthread_mutex_unlock(&s->mutex);
            return 0;
        }
        memcpy(large, data.data, (size_t)data.len);
    }
    q_record *r = &s->records[(s->read + s->count) % QUILL_QUEUE_CAPACITY];
    r->len = (size_t)data.len;
    r->day = day;
    r->split = (size_t)split;
    r->large = large;
    if (!large) memcpy(r->bytes, data.data, r->len);
    ++s->count;
    pthread_cond_signal(&s->available);
    pthread_mutex_unlock(&s->mutex);
    return 1;
}
int32_t quill_sink_put(int64_t handle, q_slice data, int64_t claimed, int64_t day, int64_t split) {
    return quill_sink_enqueue((q_sink *)(intptr_t)handle, data, claimed, 0, day, split);
}
int32_t quill_sink_put_final(int64_t handle, q_slice data, int64_t claimed, int64_t day, int64_t split) {
    return quill_sink_enqueue((q_sink *)(intptr_t)handle, data, claimed, 1, day, split);
}
void quill_sink_close(int64_t handle) {
    q_sink *s = (q_sink *)(intptr_t)handle;
    pthread_mutex_lock(&s->mutex);
    s->closing = 1;
    pthread_cond_signal(&s->available);
    pthread_cond_broadcast(&s->space);
    pthread_mutex_unlock(&s->mutex);
    if (!s->synchronous) pthread_join(s->thread, NULL);
    if (s->rotating) close(s->fd);
    pthread_cond_destroy(&s->available);
    pthread_cond_destroy(&s->space);
    pthread_mutex_destroy(&s->mutex);
    free(s->records);
    free(s);
}
