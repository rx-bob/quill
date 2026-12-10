namespace json_test;
import goosetest;
import json;

struct Values { count: i32, ok: bool, missing: i64?, text: u8[..32] }
struct Request { req_id: u8[..16] }
struct Huge { data: u8[..128] }

fn assert_json(t: goosetest::Test&, text: u8[:]) {
    var nodes:   json::Node[>..] = [];
    var decoded: u8[>..]         = [];
    let root, problem = json::parse(text, nodes, decoded);
    t.assert_eq(0, problem.len);
}

fn test_json_escaping_table(t: goosetest::Test&) {
    var out: u8[>..] = [];
    quill::append_json_string(out, "naïve\"\\\n\r\t\x08\x0c\x01");
    t.assert_eq("\"naïve\\\"\\\\\\n\\r\\t\\b\\f\\u0001\"", out);
    assert_json(t, out);
}

fn test_json_non_finite_floats_as_strings(t: goosetest::Test&) {
    let zero: f64 = 0.0;
    let one:  f64 = 1.0;
    let inf = one / zero;
    let neg = -one / zero;
    let nan = zero / zero;
    var out: u8[>..] = [];
    quill::field(out, quill::Format.Json, "inf", inf);
    quill::field(out, quill::Format.Json, "neg", neg);
    quill::field(out, quill::Format.Json, "nan", nan);
    t.assert_eq(",\"inf\":\"inf\",\"neg\":\"-inf\",\"nan\":\"nan\"", out);
}

fn test_json_golden_with_ctx_and_fields(t: goosetest::Test&) {
    let cfg = quill::Config { format: quill::Format.Json, time: quill::Time.Fixed { epoch_ns: 1796473132007000000, utc_offset_s: 0 } };
    let log = quill::new(cfg);
    let child = log.with(Request { req_id: "9f2a1c" });
    let fields = Values { count: -3, ok: true, missing: null, text: "a\"b\n" };
    var body: u8[>..] = [];
    quill::walk(body, quill::Format.Json, fields);
    var out: u8[>..] = [];
    quill::compose_json(out, child.cfg, quill::ERROR, child.cfg.time, "timeout", child.ctx, body);
    t.assert_eq("{\"time\":\"2026-12-05T12:18:52.007Z\",\"level\":\"error\",\"msg\":\"timeout\",\"req_id\":\"9f2a1c\",\"count\":-3,\"ok\":true,\"missing\":null,\"text\":\"a\\\"b\\n\"}\n", out);
    assert_json(t, out);
}

fn test_json_truncation_marker_valid_json(t: goosetest::Test&) {
    let log = quill::new(quill::Config { format: quill::Format.Json, time: quill::Time.Off });
    var data: u8[..128] = "";
    for i in 0..110 { data.push('x'); }
    let child = log.with(Huge { data: data });
    t.assert_true(child.truncated);
    var out: u8[>..] = [];
    quill::compose_json(out, child.cfg, quill::INFO, child.cfg.time, "control \x01", child.ctx, "");
    t.assert_eq("{\"level\":\"info\",\"msg\":\"control \\u0001\",\"quill_truncated\":true}\n", out);
    assert_json(t, out);
}
