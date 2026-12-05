#include <assert.h>
#include "../../src/quill_native.c"

static void *exiting_producer(void *arg) {
    q_sink *s = arg;
    assert(!quill_sink_enqueue(s, (q_slice){(const uint8_t *)"a", 1}, 0, 0, 0, 0, -1, 0, -1, -1));
    return NULL;
}
static void *reporting_producer(void *arg) {
    q_sink *s = arg;
    assert(!quill_sink_enqueue(s, (q_slice){(const uint8_t *)"b", 1}, 0, 0, 0, 0, -1, 0, -1, -1));
    int64_t own = quill_sink_take_drops((int64_t)(intptr_t)s);
    assert(own == 1);
    q_queue_pop(&s->queue); /* worker made space */
    assert(quill_sink_enqueue(s, (q_slice){(const uint8_t *)"notice=1\nline\n", 14}, own, 0, 0, 9, -1, 0, -1, -1));
    assert(quill_sink_take_drops((int64_t)(intptr_t)s) == 0);
    return NULL;
}
int main(void) {
    q_sink s = {0};
    assert(q_queue_init(&s.queue, 64, 1));
    assert(!pthread_key_create(&s.drops_key, NULL));
    assert(!pthread_mutex_init(&s.mutex, NULL));
    assert(!pthread_cond_init(&s.available, NULL));
    assert(!pthread_cond_init(&s.space, NULL));
    assert(quill_sink_enqueue(&s, (q_slice){(const uint8_t *)"full", 4}, 0, 0, 0, 0, -1, 0, -1, -1));
    pthread_t a, b;
    assert(!pthread_create(&a, NULL, exiting_producer, &s));
    assert(!pthread_join(a, NULL));
    assert(!pthread_create(&b, NULL, reporting_producer, &s));
    assert(!pthread_join(b, NULL));
    assert(quill_sink_take_all_drops((int64_t)(intptr_t)&s) == 1);
    assert(quill_sink_take_all_drops((int64_t)(intptr_t)&s) == 0);
    pthread_cond_destroy(&s.space);
    pthread_cond_destroy(&s.available);
    pthread_mutex_destroy(&s.mutex);
    pthread_key_delete(s.drops_key);
    q_queue_destroy(&s.queue);
}
