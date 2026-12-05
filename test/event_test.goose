namespace event_test;
import goosetest;

struct Fields { n: i64, pos: u64, size: f64, ok: bool, label: u8[..16] }

fn test_builder_matches_typed_fields(t: goosetest::Test&) {
    for fmt in [quill::Format.Pretty, quill::Format.Logfmt, quill::Format.Json] {
        let f = Fields { n: -1, pos: 2, size: 1.5, ok: true, label: "hello world" };
        var typed: u8[>..] = [];
        quill::walk(typed, fmt, f);
        var e = quill::Ev { fmt: fmt, color: false, body: [] };
        e.int("n", -1);
        e.uint("pos", 2);
        e.flt("size", 1.5);
        e.flag("ok", true);
        e.text("label", "hello world");
        t.assert_eq(typed, e.body);
    }
}

fn test_disabled_builder_skips_block(t: goosetest::Test&) {
    var called = false;
    let l = quill::new(quill::Config { level: quill::WARN });
    l.info("hidden") { e => called = true; };
    t.assert_false(called);
}

struct BuilderReq { req: u8[..8] }
struct BuilderCustom { n: i64 }
fn format(out: u8[>..]&, value: BuilderCustom) { format(out, "custom ", value.n); }

fn test_builder_with_child_context_and_any(t: goosetest::Test&) {
    for fmt in [quill::Format.Pretty, quill::Format.Logfmt, quill::Format.Json] {
        let parent = quill::new(quill::Config { format: fmt, color: quill::Color.Never, time: quill::Time.Off });
        let child = parent.with(BuilderReq { req: "abc" });
        var e = quill::Ev { fmt: fmt, color: false, body: [] };
        e.any("custom", BuilderCustom { n: 9 });
        var line: u8[>..] = [];
        quill::compose_from_parts(line, child.cfg, quill::INFO, child.cfg.time, "ok", child.ctx, e.body);
        if fmt == quill::Format.Pretty { t.assert_eq("INFO   ok                          req=abc custom=\"custom 9\"\n", line); }
        else if fmt == quill::Format.Logfmt { t.assert_eq("level=info msg=ok req=abc custom=\"custom 9\"\n", line); }
        else { t.assert_eq("{\"level\":\"info\",\"msg\":\"ok\",\"req\":\"abc\",\"custom\":\"custom 9\"}\n", line); }
    }
}
