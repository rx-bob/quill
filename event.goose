namespace quill;

struct Ev { fmt: Format, color: bool, body: u8[>..] }

fn any<V>(e: Ev&, key: u8[:], value: V) {
    if e.color && e.fmt == Format.Pretty { field_colored(e.body, key, value); }
    else { field(e.body, e.fmt, key, value); }
}

fn int(e: Ev&, key: u8[:], value: i64) {
    e.any(key, value);
}

fn uint(e: Ev&, key: u8[:], value: u64) {
    e.any(key, value);
}

fn flt(e: Ev&, key: u8[:], value: f64) {
    e.any(key, value);
}

fn flag(e: Ev&, key: u8[:], value: bool) {
    e.any(key, value);
}

fn text(e: Ev&, key: u8[:], value: u8[:]) {
    e.any(key, value);
}

fn trace<B, F>(l: const LoggerOf<B>&, msg: u8[:]) {
    guard enabled(l, TRACE) else { return; }
    var e = Ev { body: [], fmt: l.cfg.format, color: l.use_color };
    F(e);
    deliver(l, TRACE, msg, e.body);
}

fn debug<B, F>(l: const LoggerOf<B>&, msg: u8[:]) {
    guard enabled(l, DEBUG) else { return; }
    var e = Ev { body: [], fmt: l.cfg.format, color: l.use_color };
    F(e);
    deliver(l, DEBUG, msg, e.body);
}

fn info<B, F>(l: const LoggerOf<B>&, msg: u8[:]) {
    guard enabled(l, INFO) else { return; }
    var e = Ev { body: [], fmt: l.cfg.format, color: l.use_color };
    F(e);
    deliver(l, INFO, msg, e.body);
}

fn warn<B, F>(l: const LoggerOf<B>&, msg: u8[:]) {
    guard enabled(l, WARN) else { return; }
    var e = Ev { body: [], fmt: l.cfg.format, color: l.use_color };
    F(e);
    deliver(l, WARN, msg, e.body);
}

fn error<B, F>(l: const LoggerOf<B>&, msg: u8[:]) {
    guard enabled(l, ERROR) else { return; }
    var e = Ev { body: [], fmt: l.cfg.format, color: l.use_color };
    F(e);
    deliver(l, ERROR, msg, e.body);
}
