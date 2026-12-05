namespace context_api_test;
import goosetest;
struct Req { req_id: u8[..16] }
struct Retry { retry_in: u8[..8] }

fn test_nested_with_order_and_parent_untouched(t: goosetest::Test&) {
    let log = quill::new();
    let child = log.with(Req { req_id: "9f2a1c" });
    let nested = child.with(Retry { retry_in: "5s" });
    t.assert_eq("", log.ctx);
    t.assert_eq(" req_id=9f2a1c", child.ctx);
    t.assert_eq(" req_id=9f2a1c retry_in=5s", nested.ctx);
}

fn test_at_level_raise_only(t: goosetest::Test&) {
    let log = quill::new(quill::Config { level: quill::WARN });
    let lower = log.at_level(quill::DEBUG);
    let higher = log.at_level(quill::ERROR);
    t.assert_eq(quill::WARN, lower.cfg.level);
    t.assert_eq(quill::ERROR, higher.cfg.level);
    t.assert_eq(quill::WARN, log.cfg.level);
}

fn test_with_appends_context_golden(t: goosetest::Test&) {
    let log = quill::new(quill::Config { time: quill::Time.Off, format: quill::Format.Pretty });
    let child = log.with(Req { req_id: "9f2a1c" });
    let fields = Retry { retry_in: "5s" };
    var body: u8[>..] = [];
    quill::walk(body, child.cfg.format, fields);
    var line: u8[>..] = [];
    quill::compose_from_parts(line, child.cfg, quill::ERROR, child.cfg.time, "Database timeout", child.ctx, body);
    t.assert_eq("ERROR  Database timeout            req_id=9f2a1c retry_in=5s\n", line);
}

fn block_return_probe(log: quill::Logger) -> i32 {
    log.with(Req { req_id: "77b0e4" }) { child =>
        if child.ctx.len > 0 { return 7; }
    };
    0
}

fn test_block_with_return_from_enclosing(t: goosetest::Test&) {
    let log = quill::new();
    t.assert_eq(7, block_return_probe(log));
}

fn test_value_and_block_forms_identical(t: goosetest::Test&) {
    let log = quill::new();
    let value = log.with(Req { req_id: "77b0e4" });
    log.with(Req { req_id: "77b0e4" }) { child =>
        t.assert_eq(value.ctx, child.ctx);
        t.assert_false(child.truncated);
    };
}

struct Big { text: u8[..480] }
fn test_widen_capacity_and_keeps_ctx(t: goosetest::Test&) {
    let log = quill::new();
    let req = log.with(Req { req_id: "77b0e4" });
    let wide = quill::widen<u8[..512]>(req);
    t.assert_eq(512, wide.ctx.cap);
    t.assert_eq(req.ctx, wide.ctx);
    var text: u8[..480] = "";
    for i in 0..460 { text.push('x'); }
    let child = wide.with(Big { text: text });
    t.assert_false(child.truncated);
    t.assert_true(child.ctx.len > 460);
}

fn test_widen_preserves_sink(t: goosetest::Test&) {
    var log = quill::new();
    log.sink = 123;
    let wide = quill::widen<u8[..512]>(log);
    t.assert_eq(123, wide.sink);
}
