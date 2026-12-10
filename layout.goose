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
    let colored = l.color == Color.Always;
    match time {
        Off => {},
        _ => {
            if colored { out.append("\x1b[2m"); }
            stamp_local(out, time);
            if colored { out.append("\x1b[0m"); }
            out.append("  ");
        },
    }
    let name = level_name(lvl);
    if colored { out.append(level_sgr(lvl)); }
    out.append(name);
    pad_to(out, name.len, 5);
    if colored { out.append("\x1b[0m"); }
    out.append("  ");
    out.append(msg);
    let msg_len = codepoints(msg);
    let width = msg_col_width(l, msg_len);
    if ctx.len > 0 || fields.len > 0 {
        pad_to(out, msg_len + 1, width);
        out.append(ctx);
        out.append(fields);
    }
    out.push('\n');
}

fn deliver<B>(l: const LoggerOf<B>&, lvl: Level, msg: u8[:], fields: u8[:]) {
    var line: u8[>..] = [];
    if l.sink == 0 {
        compose_from_parts(line, l.cfg, lvl, l.cfg.time, msg, l.ctx, fields);
        if l.fd >= 0 { quill_write(l.fd, line); return; }
        match l.cfg.output {
            Stderr => { write_stderr(line); },
            _ => { write_stdout(line); },
        }
        return;
    }

    var cfg = l.cfg;
    let ratchet = cfg.format == Format.Pretty && cfg.align == Align.Ratchet;
    if ratchet { cfg.align = Align.Fixed; }
    let day = prepare_rotation_time(cfg);
    let dropped = quill_sink_take_drops(l.sink);
    var notice_boundary: i64 = -1;
    if dropped > 0 { compose_drop_notice(line, cfg, dropped, notice_boundary); }
    let split = line.len;
    compose_from_parts(line, cfg, lvl, cfg.time, msg, l.ctx, fields);
    let field_bytes = l.ctx.len + fields.len;
    let boundary = if field_bytes > 0 { line.len - 1 - field_bytes } else { -1 };
    let msg_len = if ratchet { codepoints(msg) } else { -1 };
    quill_sink_put(l.sink, line, dropped, day, split, msg_len, cfg.msg_width, boundary, notice_boundary);
}

struct DroppedFields { dropped: i64 }

fn compose_drop_notice(out: u8[>..]&, cfg: const Config&, count: i64, boundary: i64&) {
    var body: u8[>..] = [];
    let fields = DroppedFields { dropped: count };
    if cfg.color == Color.Always && cfg.format == Format.Pretty { walk_colored(body, fields); }
    else { walk(body, cfg.format, fields); }
    compose_from_parts(out, cfg, WARN, cfg.time, "quill dropped records", "", body);
    boundary = out.len - 1 - body.len;
}

struct NoFields {}

fn emit<B, T>(l: const LoggerOf<B>&, lvl: Level, msg: u8[:], fields: const T&) {
    guard enabled(l, lvl) else { return; }
    var body: u8[>..] = [];
    if l.use_color && l.cfg.format == Format.Pretty { walk_colored(body, fields); }
    else { walk(body, l.cfg.format, fields); }
    deliver(l, lvl, msg, body);
}

fn trace<B>(l: const LoggerOf<B>&, msg: u8[:]) {
    let empty = NoFields {};
    emit(l, TRACE, msg, empty);
}

fn trace<B, T>(l: const LoggerOf<B>&, msg: u8[:], fields: T) {
    emit(l, TRACE, msg, fields);
}

fn debug<B>(l: const LoggerOf<B>&, msg: u8[:]) {
    let empty = NoFields {};
    emit(l, DEBUG, msg, empty);
}

fn debug<B, T>(l: const LoggerOf<B>&, msg: u8[:], fields: T) {
    emit(l, DEBUG, msg, fields);
}

fn info<B>(l: const LoggerOf<B>&, msg: u8[:]) {
    let empty = NoFields {};
    emit(l, INFO, msg, empty);
}

fn info<B, T>(l: const LoggerOf<B>&, msg: u8[:], fields: T) {
    emit(l, INFO, msg, fields);
}

fn warn<B>(l: const LoggerOf<B>&, msg: u8[:]) {
    let empty = NoFields {};
    emit(l, WARN, msg, empty);
}

fn warn<B, T>(l: const LoggerOf<B>&, msg: u8[:], fields: T) {
    emit(l, WARN, msg, fields);
}

fn error<B>(l: const LoggerOf<B>&, msg: u8[:]) {
    let empty = NoFields {};
    emit(l, ERROR, msg, empty);
}

fn error<B, T>(l: const LoggerOf<B>&, msg: u8[:], fields: T) {
    emit(l, ERROR, msg, fields);
}

fn compose_drop_notice(out: u8[>..]&, cfg: const Config&, count: i64) {
    var boundary: i64 = -1;
    compose_drop_notice(out, cfg, count, boundary);
}
