namespace quill;
import config;
import native;

fn output_is_tty(cfg: const Config&) -> bool {
    match cfg.output {
        Stdout => quill_isatty(1) != 0,
        Stderr => quill_isatty(2) != 0,
        _ => false,
    }
}

fn resolve_format_with(cfg: const Config&, is_tty: bool) -> Format {
    if cfg.format != Format.Auto { return cfg.format; }
    match cfg.output {
        Stdout, Stderr => if is_tty { Format.Pretty } else { Format.Logfmt },
        _ => Format.Logfmt,
    }
}

fn resolve_format(cfg: const Config&) -> Format {
    if cfg.format != Format.Auto { return cfg.format; }
    resolve_format_with(cfg, output_is_tty(cfg))
}

fn resolve_color(cfg: const Config&, is_tty: bool, no_color_env: u8[:]) -> bool {
    if cfg.format != Format.Pretty { return false; }
    match cfg.color {
        Always => true,
        Never => false,
        Auto => is_tty && no_color_env.len == 0,
    }
}

var ratchet_w: i64 = 0;
fn msg_col_width(cfg: const Config&, msg_cp: i64) -> i64 {
    if cfg.align == Align.Fixed { return cfg.msg_width; }
    let candidate = if msg_cp > 64 { 64 } else { msg_cp };
    if candidate > ratchet_w { ratchet_w = candidate; }
    if ratchet_w > cfg.msg_width { ratchet_w } else { cfg.msg_width }
}

fn level_sgr(lvl: Level) -> u8[:] {
    match lvl { 0 => "\x1b[2m", 1 => "\x1b[36m", 2 => "\x1b[32m", 3 => "\x1b[33m", 4 => "\x1b[1;31m", _ => "\x1b[2m" }
}

fn walk_colored<T>(out: u8[>..]&, f: const T&) {
    const for <N, A> in fields<T> { field_colored(out, N, f.A); }
}

fn field_colored<V>(out: u8[>..]&, key: u8[:], v: const V&) {
    out.append(" \x1b[2m");
    out.append(key);
    out.append("=\x1b[0m");
    value_kv(out, v);
}

fn field_colored<V>(out: u8[>..]&, key: u8[:], v: V?) {
    out.append(" \x1b[2m");
    out.append(key);
    out.append("=\x1b[0m");
    value_kv(out, v);
}
