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
