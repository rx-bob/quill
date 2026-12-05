#ifndef QUILL_QUEUE_H
#define QUILL_QUEUE_H

#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

/* The caller serializes all operations. A peeked payload remains reserved until
 * pop, so the consumer can release its lock while writing the complete line. */
typedef struct {
    size_t offset, len, span, split;
    int64_t day, msg_len, width, boundary, notice_boundary;
} q_queue_record;

typedef struct {
    uint8_t *arena;
    q_queue_record *records;
    size_t arena_capacity, record_capacity;
    size_t read, count, tail, used;
} q_queue;

static int q_queue_init(q_queue *q, size_t arena_capacity, size_t record_capacity) {
    memset(q, 0, sizeof(*q));
    if (!arena_capacity || !record_capacity || record_capacity > SIZE_MAX / sizeof(*q->records)) return 0;
    q->arena = malloc(arena_capacity);
    q->records = calloc(record_capacity, sizeof(*q->records));
    if (!q->arena || !q->records) {
        free(q->arena);
        free(q->records);
        memset(q, 0, sizeof(*q));
        return 0;
    }
    q->arena_capacity = arena_capacity;
    q->record_capacity = record_capacity;
    return 1;
}

static void q_queue_destroy(q_queue *q) {
    free(q->arena);
    free(q->records);
    memset(q, 0, sizeof(*q));
}

/* Record needs one contiguous span: padding until end belongs to that record
 * and is reclaimed when it is popped. Return 0 when either bound is full. */
static int q_queue_push(q_queue *q, const uint8_t *data, size_t len, int64_t day, size_t split) {
    if (len > q->arena_capacity || q->count == q->record_capacity) return 0;
    if (!q->count) { q->tail = 0; q->used = 0; }
    size_t remaining = q->arena_capacity - q->tail;
    size_t padding = len > remaining ? remaining : 0;
    if (padding > q->arena_capacity - q->used ||
        len > q->arena_capacity - q->used - padding) return 0;
    size_t offset = padding ? 0 : q->tail;
    q_queue_record *r = &q->records[(q->read + q->count) % q->record_capacity];
    r->offset = offset;
    r->len = len;
    r->span = padding + len;
    r->day = day;
    r->split = split;
    if (len) memcpy(q->arena + offset, data, len);
    q->tail = (offset + len) % q->arena_capacity;
    q->used += r->span;
    q->count++;
    return 1;
}

static const uint8_t *q_queue_peek(const q_queue *q, size_t *len) {
    if (!q->count) { *len = 0; return NULL; }
    const q_queue_record *r = &q->records[q->read];
    *len = r->len;
    return q->arena + r->offset;
}

static void q_queue_pop(q_queue *q) {
    if (!q->count) return;
    q->used -= q->records[q->read].span;
    q->read = (q->read + 1) % q->record_capacity;
    q->count--;
    if (!q->count) { q->tail = 0; q->used = 0; }
}
#endif
