#ifndef _DEFAULT_SOURCE
#define _DEFAULT_SOURCE 1
#endif

#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/uio.h>
#include <time.h>
#include <unistd.h>
#include "quill_queue.h"

typedef struct { const uint8_t *data; int64_t len; } q_slice;

int32_t quill_isatty(int32_t fd) { return isatty(fd); }

int64_t quill_utc_offset_s(int64_t epoch_s) {
    time_t instant = (time_t)epoch_s;
    struct tm local;
    return localtime_r(&instant, &local) ? (int64_t)local.tm_gmtoff : 0;
}

int32_t quill_open_append(q_slice path) {
    char name[1024];
    if (path.len <= 0 || path.len >= (int64_t)sizeof(name) ||
        memchr(path.data, 0, (size_t)path.len)) {
        errno = EINVAL;
        return -1;
    }
    memcpy(name, path.data, (size_t)path.len);
    name[path.len] = 0;
    return open(name, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC, 0644);
}

int64_t quill_write(int32_t fd, q_slice data) {
    int64_t offset = 0;
    while (offset < data.len) {
        ssize_t written = write(fd, data.data + offset, (size_t)(data.len - offset));
        if (written < 0 && errno == EINTR) continue;
        if (written <= 0) return -1;
        offset += written;
    }
    return offset;
}

int32_t quill_close(int32_t fd) { return close(fd); }

int64_t quill_file_size(int32_t fd) {
    struct stat status;
    return fstat(fd, &status) == 0 ? (int64_t)status.st_size : -1;
}

int64_t quill_min_level(void) { return 0; }

#define QUILL_ARENA_CAPACITY (32u * 1024u * 1024u)

typedef struct {
    pthread_mutex_t mutex;
    pthread_cond_t available, space;
    pthread_t thread;
    pthread_key_t drops_key;
    q_queue queue;
    int closing, fd;
    int64_t dropped;
    int synchronous, rotating, daily, day_valid, keep;
    int64_t max_bytes, bytes, last_day, ratchet;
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
static void quill_sink_write_one(q_sink *s, const uint8_t *data, size_t len, int64_t day,
                                 int64_t msg_len, int64_t width, int64_t boundary) {
    static const char spaces[] = "                                                                ";
    size_t extra = 0;
    if (msg_len >= 0) {
        int64_t candidate = msg_len < 64 ? msg_len : 64;
        if (candidate > s->ratchet) s->ratchet = candidate;
        int64_t desired = s->ratchet > width ? s->ratchet : width;
        int64_t base = width > msg_len + 1 ? width - msg_len - 1 : 0;
        int64_t target = desired > msg_len + 1 ? desired - msg_len - 1 : 0;
        if (boundary >= 0 && (size_t)boundary <= len && target > base) extra = (size_t)(target - base);
    }
    size_t total = len + extra;
    if (s->rotating) {
        if ((s->max_bytes > 0 && s->bytes > 0 && s->bytes + (int64_t)total > s->max_bytes) ||
            (s->daily && s->day_valid && day != s->last_day)) quill_rotate(s);
        s->last_day = day;
        s->day_valid = 1;
    }
    struct iovec vec[3];
    int count;
    if (extra) {
        vec[0] = (struct iovec){(void *)data, (size_t)boundary};
        vec[1] = (struct iovec){(void *)spaces, extra};
        vec[2] = (struct iovec){(void *)(data + boundary), len - (size_t)boundary};
        count = 3;
    } else { vec[0] = (struct iovec){(void *)data, len}; count = 1; }
    int first = 0;
    size_t written = 0;
    while (first < count) {
        ssize_t n = writev(s->fd, vec + first, count - first);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) break;
        written += (size_t)n;
        size_t used = (size_t)n;
        while (first < count && used >= vec[first].iov_len) { used -= vec[first].iov_len; first++; }
        if (first < count && used) { vec[first].iov_base = (uint8_t *)vec[first].iov_base + used; vec[first].iov_len -= used; }
    }
    if (s->rotating) s->bytes += (int64_t)written;
}

static void quill_sink_write(q_sink *s, const uint8_t *data, size_t len, int64_t day, size_t split,
                             int64_t msg_len, int64_t width, int64_t boundary, int64_t notice_boundary) {
    if (split > 0 && split < len) {
        quill_sink_write_one(s, data, split, day, msg_len < 0 ? -1 : 21, width, notice_boundary);
        quill_sink_write_one(s, data + split, len - split, day, msg_len, width,
                             boundary < 0 ? -1 : boundary - (int64_t)split);
    } else quill_sink_write_one(s, data, len, day, msg_len, width, boundary);
}

/* Queue storage is pinned until the consumer pops it. Adjacent plain records
 * can share one write. PIPE_BUF keeps small records atomic with respect to
 * other writers, and the per-record path handles rotation and ratcheting. */
#ifdef __linux__
static size_t quill_plain_batch(const q_sink *s, const q_queue_record *head, size_t *bytes) {
    size_t count = 1;
    if (s->rotating || head->msg_len >= 0 || head->split || *bytes >= PIPE_BUF) return count;
    while (count < s->queue.count && count < 32) {
        size_t index = (s->queue.read + count) % s->queue.record_capacity;
        const q_queue_record *next = &s->queue.records[index];
        if (next->msg_len >= 0 || next->split || next->offset != head->offset + *bytes ||
            next->len > PIPE_BUF - *bytes) break;
        *bytes += next->len;
        ++count;
    }
    return count;
}
#endif

static void *quill_sink_worker(void *arg) {
    q_sink *s = arg;
#ifdef __linux__
    int recently_active = 0;
#endif
    for (;;) {
        pthread_mutex_lock(&s->mutex);
#ifdef __linux__
        /* After a drain, give a burst time to refill the queue without making
         * its first producer wake a waiting thread. A cold sink wakes promptly. */
        if (recently_active && !s->queue.count && !s->closing) {
            pthread_mutex_unlock(&s->mutex);
            const struct timespec batch_interval = {0, 2000000};
            nanosleep(&batch_interval, NULL);
            pthread_mutex_lock(&s->mutex);
        }
#endif
        while (!s->queue.count && !s->closing) pthread_cond_wait(&s->available, &s->mutex);
        if (!s->queue.count && s->closing) { pthread_mutex_unlock(&s->mutex); break; }
        size_t len;
        const uint8_t *payload = q_queue_peek(&s->queue, &len);
        q_queue_record meta = s->queue.records[s->queue.read];
        size_t count = 1;
#ifdef __linux__
        count = quill_plain_batch(s, &meta, &len);
        recently_active = 1;
#endif
        pthread_mutex_unlock(&s->mutex);
        quill_sink_write(s, payload, len, meta.day, meta.split, meta.msg_len, meta.width, meta.boundary, meta.notice_boundary);
        pthread_mutex_lock(&s->mutex);
        for (size_t i = 0; i < count; ++i) q_queue_pop(&s->queue);
        pthread_cond_broadcast(&s->space);
        pthread_mutex_unlock(&s->mutex);
    }
    return NULL;
}

int32_t quill_jit(void) { return 0; }
static q_sink *quill_sink_create(int32_t fd, int synchronous, int32_t capacity) {
    q_sink *s = calloc(1, sizeof(*s));
    if (!s) return NULL;
    if (!synchronous && !q_queue_init(&s->queue, QUILL_ARENA_CAPACITY, (size_t)capacity))
        goto free_sink;
    if (pthread_key_create(&s->drops_key, NULL)) goto free_queue;
    s->fd = fd;
    s->synchronous = synchronous;
    if (pthread_mutex_init(&s->mutex, NULL)) goto delete_key;
    if (pthread_cond_init(&s->available, NULL)) goto destroy_mutex;
    if (pthread_cond_init(&s->space, NULL)) goto destroy_available;
    if (!synchronous && pthread_create(&s->thread, NULL, quill_sink_worker, s))
        goto destroy_space;
    return s;

destroy_space:
    pthread_cond_destroy(&s->space);
destroy_available:
    pthread_cond_destroy(&s->available);
destroy_mutex:
    pthread_mutex_destroy(&s->mutex);
delete_key:
    pthread_key_delete(s->drops_key);
free_queue:
    q_queue_destroy(&s->queue);
free_sink:
    free(s);
    return NULL;
}
int64_t quill_sink_open(int32_t fd, int32_t capacity) {
    return (int64_t)(intptr_t)quill_sink_create(fd, 0, capacity);
}
int64_t quill_sink_open_rotating(int32_t fd, q_slice path, int64_t max_bytes, int32_t keep, int32_t daily, int32_t synchronous, int32_t capacity) {
    if (path.len <= 0 || path.len >= 1024) return 0;
    q_sink *s = quill_sink_create(fd, synchronous, capacity);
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
/* A producer claims only its own pending drops; the aggregate also retains
 * drops from threads that exit before they can report them. */
int64_t quill_sink_take_drops(int64_t handle) {
    q_sink *s = (q_sink *)(intptr_t)handle;
    int64_t n = (int64_t)(uintptr_t)pthread_getspecific(s->drops_key);
    if (!n || pthread_setspecific(s->drops_key, NULL) != 0) return 0;
    pthread_mutex_lock(&s->mutex);
    s->dropped -= n;
    pthread_mutex_unlock(&s->mutex);
    return n;
}
int64_t quill_sink_take_all_drops(int64_t handle) {
    q_sink *s = (q_sink *)(intptr_t)handle;
    pthread_mutex_lock(&s->mutex);
    int64_t n = s->dropped;
    s->dropped = 0;
    pthread_setspecific(s->drops_key, NULL);
    pthread_mutex_unlock(&s->mutex);
    return n;
}
static void quill_sink_restore_drops(q_sink *s, int64_t count) {
    uintptr_t pending = (uintptr_t)pthread_getspecific(s->drops_key);
    /* If the runtime cannot store a thread value, retain the count in the
     * aggregate so close still reports it. */
    pthread_setspecific(s->drops_key, (void *)(pending + (uintptr_t)count));
    s->dropped += count;
}
static int32_t quill_sink_enqueue(q_sink *s, q_slice data, int64_t claimed, int blocking, int64_t day, int64_t split, int64_t msg_len, int64_t width, int64_t boundary, int64_t notice_boundary) {
    if (data.len < 0) return 0;
    pthread_mutex_lock(&s->mutex);
    if (s->synchronous) {
        quill_sink_write(s, data.data, (size_t)data.len, day, (size_t)split, msg_len, width, boundary, notice_boundary);
        pthread_mutex_unlock(&s->mutex);
        return 1;
    }
    if ((uint64_t)data.len > s->queue.arena_capacity) {
        quill_sink_restore_drops(s, claimed + (blocking ? 0 : 1));
        pthread_mutex_unlock(&s->mutex);
        return 0;
    }
    while (!s->closing && !q_queue_push(&s->queue, data.data, (size_t)data.len, day, (size_t)split)) {
        if (!blocking) {
            quill_sink_restore_drops(s, claimed + 1);
            pthread_mutex_unlock(&s->mutex);
            return 0;
        }
        pthread_cond_wait(&s->space, &s->mutex);
    }
    if (s->closing) {
        quill_sink_restore_drops(s, claimed + (blocking ? 0 : 1));
        pthread_mutex_unlock(&s->mutex);
        return 0;
    }
    q_queue_record *r = &s->queue.records[(s->queue.read + s->queue.count - 1) % s->queue.record_capacity];
    r->msg_len = msg_len; r->width = width; r->boundary = boundary; r->notice_boundary = notice_boundary;
    if (s->queue.count == 1) pthread_cond_signal(&s->available);
    pthread_mutex_unlock(&s->mutex);
    return 1;
}
int32_t quill_sink_put(int64_t handle, q_slice data, int64_t claimed, int64_t day, int64_t split, int64_t msg_len, int64_t width, int64_t boundary, int64_t notice_boundary) {
    return quill_sink_enqueue((q_sink *)(intptr_t)handle, data, claimed, 0, day, split, msg_len, width, boundary, notice_boundary);
}
int32_t quill_sink_put_final(int64_t handle, q_slice data, int64_t claimed, int64_t day, int64_t split, int64_t msg_len, int64_t width, int64_t boundary, int64_t notice_boundary) {
    return quill_sink_enqueue((q_sink *)(intptr_t)handle, data, claimed, 1, day, split, msg_len, width, boundary, notice_boundary);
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
    pthread_key_delete(s->drops_key);
    q_queue_destroy(&s->queue);
    free(s);
}
