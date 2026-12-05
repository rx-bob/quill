namespace quill;
import os;

// A logger owns its file descriptor. Close the original once all copies stop writing.
fn close<B>(l: LoggerOf<B>&) {
    if l.fd >= 0 {
        quill_close(l.fd);
        l.fd = -1;
    }
    flush_stdout();
}
