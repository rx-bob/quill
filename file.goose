namespace quill;
import os;

// A logger owns its file descriptor. Close the original once all copies stop writing.
fn close<B>(l: LoggerOf<B>&) {
    if l.sink != 0 {
        let dropped = quill_sink_take_all_drops(l.sink);
        if dropped > 0 {
            var notice: u8[>..] = [];
            var cfg = l.cfg;
            let ratchet = cfg.format == Format.Pretty && cfg.align == Align.Ratchet;
            if ratchet { cfg.align = Align.Fixed; }
            let day = prepare_rotation_time(cfg);
            var boundary: i64 = -1;
            compose_drop_notice(notice, cfg, dropped, boundary);
            quill_sink_put_final(l.sink, notice, dropped, day, 0, if ratchet { 21 } else { -1 }, cfg.msg_width, boundary, -1);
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

// Resolve the clock once when daily rotation and the line both need it.
fn prepare_rotation_time(cfg: Config&) -> i64 {
    match cfg.output {
        RotatingFile f => {
            if f.daily {
                let requested = cfg.time;
                let effective = if requested == Time.Off { Time.Default } else { requested };
                let ns, offset = now(effective);
                if requested == Time.Default { cfg.time = Time.Fixed { epoch_ns: ns, utc_offset_s: offset }; }
                return floor_div(floor_div(ns, 1000000000) + offset, 86400);
            }
        },
        _ => {},
    }
    0
}
