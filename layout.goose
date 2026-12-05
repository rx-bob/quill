namespace quill;
import os;

fn codepoints(s: u8[:]) -> i64 {
    var count: i64 = 0;
    for byte in s {
        if (byte & 0xc0) != 0x80 { count += 1; }
    }
    count
}

fn pad_to(out: u8[>..]&, written: i64, width: i64) {
    for i in written..width { out.push(' '); }
}

fn compose_from_parts(out: u8[>..]&, l: const Config&, lvl: Level, time: Time,
                      msg: u8[:], ctx: u8[:], fields: u8[:]) {
    if l.format == Format.Json {
        compose_json(out, l, lvl, time, msg, ctx, fields);
        return;
    }
    if l.format == Format.Logfmt {
        compose_logfmt(out, l, lvl, time, msg, ctx, fields);
        return;
    }
    match time {
        Off => {},
        _ => { stamp_local(out, time); out.append("  "); },
    }
    let name = level_name(lvl);
    out.append(name);
    pad_to(out, name.len, 5);
    out.append("  ");
    out.append(msg);
    if ctx.len > 0 || fields.len > 0 {
        pad_to(out, codepoints(msg) + 1, l.msg_width);
        out.append(ctx);
        out.append(fields);
    }
    out.push('\n');
}

fn deliver<B>(l: const LoggerOf<B>&, lvl: Level, msg: u8[:], fields: u8[:]) {
    var line: u8[>..] = [];
    compose_from_parts(line, l.cfg, lvl, l.cfg.time, msg, l.ctx, fields);
    match l.cfg.output {
        Stderr => { write_stderr(line); },
        _ => { write_stdout(line); },
    }
}

struct NoFields {}

fn emit<B,T>(l: const LoggerOf<B>&, lvl: Level, msg: u8[:], fields: const T&) {
    guard enabled(l, lvl) else { return; }
    var body: u8[>..] = [];
    walk(body, l.cfg.format, fields);
    deliver(l, lvl, msg, body);
}

fn trace<B>(l: const LoggerOf<B>&, msg: u8[:]) {
    let empty = NoFields {};
    emit(l, TRACE, msg, empty);
}

fn trace<B,T>(l: const LoggerOf<B>&, msg: u8[:], fields: T) {
    emit(l, TRACE, msg, fields);
}

fn debug<B>(l: const LoggerOf<B>&, msg: u8[:]) {
    let empty = NoFields {};
    emit(l, DEBUG, msg, empty);
}

fn debug<B,T>(l: const LoggerOf<B>&, msg: u8[:], fields: T) {
    emit(l, DEBUG, msg, fields);
}

fn info<B>(l: const LoggerOf<B>&, msg: u8[:]) {
    let empty = NoFields {};
    emit(l, INFO, msg, empty);
}

fn info<B,T>(l: const LoggerOf<B>&, msg: u8[:], fields: T) {
    emit(l, INFO, msg, fields);
}

fn warn<B>(l: const LoggerOf<B>&, msg: u8[:]) {
    let empty = NoFields {};
    emit(l, WARN, msg, empty);
}

fn warn<B,T>(l: const LoggerOf<B>&, msg: u8[:], fields: T) {
    emit(l, WARN, msg, fields);
}

fn error<B>(l: const LoggerOf<B>&, msg: u8[:]) {
    let empty = NoFields {};
    emit(l, ERROR, msg, empty);
}

fn error<B,T>(l: const LoggerOf<B>&, msg: u8[:], fields: T) {
    emit(l, ERROR, msg, fields);
}
