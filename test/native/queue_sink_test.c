#include <assert.h>
#include "../../src/quill_native.c"

/* No worker: the small queue remains full deterministically. */
int main(void) {
    q_sink s = {0};
    assert(q_queue_init(&s.queue, 16, 2));
    assert(!pthread_key_create(&s.drops_key, NULL));
    assert(!pthread_mutex_init(&s.mutex, NULL));
    assert(!pthread_cond_init(&s.available, NULL));
    assert(!pthread_cond_init(&s.space, NULL));
    assert(quill_sink_enqueue(&s, (q_slice){(const uint8_t *)"12345678", 8}, 0, 0, 1, 0, -1, 28, -1, -1));
    assert(quill_sink_enqueue(&s, (q_slice){(const uint8_t *)"abcdef", 6}, 0, 0, 2, 0, -1, 28, -1, -1));
    assert(!quill_sink_enqueue(&s, (q_slice){(const uint8_t *)"x", 1}, 0, 0, 3, 0, -1, 28, -1, -1));
    assert(s.dropped == 1);
    q_queue_pop(&s.queue);
    assert(!quill_sink_enqueue(&s, (q_slice){(const uint8_t *)"01234567890123456", 17}, 0, 0, 3, 0, -1, 28, -1, -1));
    assert(s.dropped == 2);
    q_queue_pop(&s.queue);
    assert(quill_sink_enqueue(&s, (q_slice){(const uint8_t *)"ok", 2}, 0, 0, 4, 0, -1, 28, -1, -1));
    assert(s.dropped == 2);
    pthread_key_delete(s.drops_key);
    pthread_cond_destroy(&s.space);
    pthread_cond_destroy(&s.available);
    pthread_mutex_destroy(&s.mutex);
    q_queue_destroy(&s.queue);
}
