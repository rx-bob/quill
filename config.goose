namespace quill;
import native;
import os;
import std;
import term;

type Level = u8;
let TRACE: Level = 0;  let DEBUG: Level = 1;  let INFO: Level = 2;
let WARN:  Level = 3;  let ERROR: Level = 4;  let OFF: Level = 5;

enum Format { Auto, Pretty, Logfmt, Json }
enum Color { Auto, Always, Never }
enum Align { Fixed, Ratchet }
enum Time { Default, Off, Fixed { epoch_ns: i64, utc_offset_s: i64 } }
enum Output { Stdout, Stderr,
              File { path: u8[..256] },
              RotatingFile { path: u8[..256], max_bytes: i64 = 10485760, keep: i32 = 5, daily: bool = false } }

struct Config {
    level: Level = INFO, format: Format = Format.Auto, output: Output = Output.Stdout,
    color: Color = Color.Auto, align: Align = Align.Fixed, msg_width: i32 = 28,
    time:  Time  = Time.Default, async: bool = false, queue: i32 = 8192,
}

struct LoggerOf<B> {
    cfg:       Config,
    use_color: bool,
    fd:        i32,
    ctx:       B,
    truncated: bool = false,
    sink:      i64  = 0,
}
type Logger = LoggerOf<u8[..128]>;

var reported_jit_fallback = false;

fn report_jit_fallback() {
    if !reported_jit_fallback {
        write_stderr("quill: async mode needs a built program; logging synchronously\n");
        reported_jit_fallback = true;
    }
}

fn new(cfg: Config = Config { .. }) -> Logger {
    var resolved = cfg;
    if resolved.queue < 1 { resolved.queue = 8192; }
    var fd: i32 = -1;
    match resolved.output {
        File f => {
            fd = quill_open_append(f.path);
            if fd < 0 {
                var notice: u8[>..] = [];
                format(notice, "quill: cannot open ", f.path, "; logging to stderr\n");
                write_stderr(notice);
                resolved.output = Output.Stderr;
            }
        },
        RotatingFile f => {
            fd = quill_open_append(f.path);
            if fd < 0 {
                var notice: u8[>..] = [];
                format(notice, "quill: cannot open ", f.path, "; logging to stderr\n");
                write_stderr(notice);
                resolved.output = Output.Stderr;
            } else { resolved.async = true; }
        },
        _ => {},
    }
    let is_tty = output_is_tty(resolved);
    resolved.format = resolve_format_with(resolved, is_tty);
    var no_color: u8[>..] = [];
    env("NO_COLOR", no_color);
    let use_color = resolve_color(resolved, is_tty, no_color);
    resolved.color = if use_color { Color.Always } else { Color.Never };
    var sink: i64 = 0;
    if resolved.async {
        let jit = quill_jit() != 0;
        if jit { report_jit_fallback(); }
        match resolved.output {
            RotatingFile f => {
                sink = quill_sink_open_rotating(fd, f.path, f.max_bytes, f.keep, if f.daily { 1 } else { 0 }, if jit { 1 } else { 0 }, resolved.queue);
                if sink != 0 { fd = -1; }
            },
            _ => {
                if !jit {
                    let dest = if fd >= 0 { fd } else if resolved.output == Output.Stderr { 2 } else { 1 };
                    sink = quill_sink_open(dest, resolved.queue);
                }
            },
        }
        if sink == 0 {
            if !jit { write_stderr("quill: cannot start async sink; logging synchronously\n"); }
            resolved.async = false;
        }
    }
    Logger { cfg: resolved, use_color: use_color, fd: fd, ctx: "", sink: sink }
}

fn enabled<B>(l: const LoggerOf<B>&, lvl: Level) -> bool {
    lvl >= quill_min_level() && lvl >= l.cfg.level && lvl < OFF
}

fn level_name(lvl: Level) -> u8[:] {
    match lvl {
        0 => "TRACE",
        1 => "DEBUG",
        2 => "INFO",
        3 => "WARN",
        4 => "ERROR",
        _ => "OFF",
    }
}
