namespace term_test;
import goosetest;
import quill.term;
import quill.config;

fn test_resolve_format_table(t: goosetest::Test&) {
    let cfg = quill::Config { .. };
    t.assert_eq(quill::Format.Pretty, quill::resolve_format_with(cfg, true));
    t.assert_eq(quill::Format.Logfmt, quill::resolve_format_with(cfg, false));
    let err = quill::Config { output: quill::Output.Stderr, .. };
    t.assert_eq(quill::Format.Pretty, quill::resolve_format_with(err, true));
    let file = quill::Config { output: quill::Output.File { path: "test" }, .. };
    t.assert_eq(quill::Format.Logfmt, quill::resolve_format_with(file, true));
    let json = quill::Config { format: quill::Format.Json, .. };
    t.assert_eq(quill::Format.Json, quill::resolve_format_with(json, false));
}

fn test_resolve_color_matrix(t: goosetest::Test&) {
    let cfg = quill::Config { format: quill::Format.Pretty, .. };
    t.assert_eq(true, quill::resolve_color(cfg, true, ""));
    t.assert_eq(false, quill::resolve_color(cfg, false, ""));
    t.assert_eq(false, quill::resolve_color(cfg, true, "1"));
    let always = quill::Config { format: quill::Format.Pretty, color: quill::Color.Always, .. };
    t.assert_eq(true, quill::resolve_color(always, false, "1"));
    let never = quill::Config { format: quill::Format.Pretty, color: quill::Color.Never, .. };
    t.assert_eq(false, quill::resolve_color(never, true, ""));
    let machine = quill::Config { format: quill::Format.Logfmt, color: quill::Color.Always, .. };
    t.assert_eq(false, quill::resolve_color(machine, true, ""));
}

fn test_ratchet_grows_and_caps(t: goosetest::Test&) {
    quill::ratchet_w = 0;
    let cfg = quill::Config { align: quill::Align.Ratchet, msg_width: 28, .. };
    t.assert_eq(28, quill::msg_col_width(cfg, 10));
    t.assert_eq(35, quill::msg_col_width(cfg, 35));
    t.assert_eq(35, quill::msg_col_width(cfg, 20));
    t.assert_eq(64, quill::msg_col_width(cfg, 100));
    let fixed = quill::Config { align: quill::Align.Fixed, msg_width: 28, .. };
    t.assert_eq(28, quill::msg_col_width(fixed, 100));
}

fn test_color_pretty_golden(t: goosetest::Test&) {
    let cfg = quill::Config { format: quill::Format.Pretty, color: quill::Color.Always, time: quill::Time.Off, .. };
    var out: u8[>..] = [];
    quill::compose_from_parts(out, cfg, quill::INFO, cfg.time, "ok", "", "");
    t.assert_eq("\x1b[32mINFO \x1b[0m  ok\n", out);
    var body: u8[>..] = [];
    let port: i64 = 8080;
    quill::field_colored(body, "port", port);
    t.assert_eq(" \x1b[2mport=\x1b[0m8080", body);
}

struct ColoredFields { port: i64, env: u8[..8] }
fn strip_ansi(out: u8[>..]&, s: u8[:]) {
    var i: i64 = 0;
    while i < s.len {
        if s[i] == 0x1b && i + 1 < s.len && s[i + 1] == '[' {
            i += 2;
            while i < s.len && s[i] != 'm' { i += 1; }
            if i < s.len { i += 1; }
        } else { out.push(s[i]); i += 1; }
    }
}

fn test_color_stripped_equals_plain_golden(t: goosetest::Test&) {
    let fields = ColoredFields { port: 8080, env: "prod" };
    let plain_cfg = quill::Config { format: quill::Format.Pretty, color: quill::Color.Never, .. };
    let color_cfg = quill::Config { format: quill::Format.Pretty, color: quill::Color.Always, .. };
    let tm = quill::Time.Fixed { epoch_ns: 1796473129204000000, utc_offset_s: 3600 };
    var plain_fields:   u8[>..] = [];
    var colored_fields: u8[>..] = [];
    quill::walk(plain_fields, quill::Format.Pretty, fields);
    quill::walk_colored(colored_fields, fields);
    var plain:   u8[>..] = [];
    var colored: u8[>..] = [];
    quill::compose_from_parts(plain, plain_cfg, quill::INFO, tm, "Server started", " req=1", plain_fields);
    quill::compose_from_parts(colored, color_cfg, quill::INFO, tm, "Server started", " req=1", colored_fields);
    var stripped: u8[>..] = [];
    strip_ansi(stripped, colored);
    t.assert_eq(plain, stripped);
}

fn test_machine_formats_never_colored(t: goosetest::Test&) {
    for fmt in [quill::Format.Logfmt, quill::Format.Json] {
        let cfg = quill::Config { format: fmt, color: quill::Color.Always, time: quill::Time.Off, .. };
        let log = quill::new(cfg);
        t.assert_false(log.use_color);
        var line: u8[>..] = [];
        quill::compose_from_parts(line, log.cfg, quill::INFO, log.cfg.time, "ok", "", "");
        var stripped: u8[>..] = [];
        strip_ansi(stripped, line);
        t.assert_eq(line, stripped);
    }
}

fn test_ratchet_observes_message_without_fields(t: goosetest::Test&) {
    quill::ratchet_w = 0;
    let cfg = quill::Config { format: quill::Format.Pretty, color: quill::Color.Never, align: quill::Align.Ratchet, msg_width: 4, .. };
    var first: u8[>..] = [];
    quill::compose_from_parts(first, cfg, quill::INFO, quill::Time.Off, "12345678", "", "");
    var second: u8[>..] = [];
    quill::compose_from_parts(second, cfg, quill::INFO, quill::Time.Off, "abc", "", " k=1");
    t.assert_eq("INFO   abc     k=1\n", second);
}
