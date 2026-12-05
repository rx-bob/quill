namespace quill;
import clock;
import os;
import config;
import encode;

fn stamp_utc_rfc3339(out: u8[>..]&, ns: i64) {
    let seconds = floor_div(ns, 1000000000);
    let millis = (ns % 1000000000) / 1000000;
    let days = floor_div(seconds, 86400);
    let daytime = seconds - days * 86400;
    let year, month, day = civil_from_days(days);
    format_int(out, year, 10, 4, '0');
    out.push('-');
    format_int(out, month, 10, 2, '0');
    out.push('-');
    format_int(out, day, 10, 2, '0');
    out.push('T');
    format_int(out, daytime / 3600, 10, 2, '0');
    out.push(':');
    format_int(out, daytime / 60 % 60, 10, 2, '0');
    out.push(':');
    format_int(out, daytime % 60, 10, 2, '0');
    out.push('.');
    format_int(out, millis, 10, 3, '0');
    out.push('Z');
}

fn level_lower(lvl: Level) -> u8[:] {
    match lvl { 0 => "trace", 1 => "debug", 2 => "info", 3 => "warn", 4 => "error", _ => "off" }
}

fn compose_logfmt(out: u8[>..]&, cfg: const Config&, lvl: Level, time: Time, msg: u8[:], ctx: u8[:], fields: u8[:]) {
    match time {
        Off => {},
        _ => {
            let ns = match time { Fixed f => f.epoch_ns, _ => time_ns() };
            out.append("time=");
            stamp_utc_rfc3339(out, ns);
            out.push(' ');
        },
    }
    out.append("level=");
    out.append(level_lower(lvl));
    out.append(" msg=");
    if needs_quote(msg) { append_quoted(out, msg); } else { out.append(msg); }
    out.append(ctx);
    out.append(fields);
    out.push('\n');
}
