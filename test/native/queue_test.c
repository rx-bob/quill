#include <assert.h>
#include <string.h>
#include "../../src/quill_queue.h"

static void expect(q_queue *q, const char *expected) {
    size_t len;
    const uint8_t *p = q_queue_peek(q, &len);
    assert(p && len == strlen(expected));
    assert(!memcmp(p, expected, len));
}

int main(void) {
    q_queue q;
    assert(q_queue_init(&q, 12, 3));
    assert(q_queue_push(&q, (const uint8_t *)"aaaa", 4, 0, 0));
    assert(q_queue_push(&q, (const uint8_t *)"bbbb", 4, 0, 0));
    assert(q_queue_push(&q, (const uint8_t *)"c", 1, 0, 0));
    assert(!q_queue_push(&q, (const uint8_t *)"d", 1, 0, 0)); /* descriptor bound */
    expect(&q, "aaaa"); q_queue_pop(&q);
    assert(q_queue_push(&q, (const uint8_t *)"dddd", 4, 0, 0)); /* wraps, with padding */
    assert(!q_queue_push(&q, (const uint8_t *)"x", 1, 0, 0));
    expect(&q, "bbbb"); q_queue_pop(&q);
    expect(&q, "c"); q_queue_pop(&q);
    expect(&q, "dddd"); q_queue_pop(&q);
    assert(!q_queue_push(&q, (const uint8_t *)"0123456789012", 13, 0, 0)); /* oversize */
    assert(q_queue_push(&q, (const uint8_t *)"012345678901", 12, 0, 0));
    expect(&q, "012345678901"); q_queue_pop(&q);
    assert(q_queue_push(&q, (const uint8_t *)"z", 1, 0, 0));
    expect(&q, "z"); q_queue_pop(&q);
    q_queue_destroy(&q);
    return 0;
}
