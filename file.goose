namespace quill;
import os;

// A logger owns its file descriptor. Close the original once all copies stop writing.
fn close<B>(l: LoggerOf<B>&) {
    if l.sink != 0 {
        let dropped = quill_sink_take_drops(l.sink);
        if dropped > 0 {
            var notice: u8[>..] = [];
            compose_drop_notice(notice, l.cfg, dropped);
            quill_sink_put_final(l.sink, notice, dropped, rotation_day(l.cfg.time), 0);
        }
        quill_sink_close(l.sink);
        l.sink = 0;
    }
    if l.fd >= 0 {
        quill_close(l.fd);
        l.fd = -1;
    }
    flush_stdout();
}

// Time.Off suppresses timestamps but rotation still follows the local day.
fn rotation_day(t: Time) -> i64 {
    let effective = if t == Time.Off { Time.Default } else { t };
    let ns, offset = now(effective);
    floor_div(floor_div(ns, 1000000000) + offset, 86400)
}
