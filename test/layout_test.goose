namespace layout_test;
import goosetest;

fn test_pretty_fixed_columns_golden(t: goosetest::Test&) {
    let cfg = quill::Config { format: quill::Format.Pretty };
    let time = quill::Time.Fixed { epoch_ns: 1796473129204000000, utc_offset_s: 3600 };
    var out: u8[>..] = [];
    quill::compose_from_parts(out, cfg, quill::INFO, time, "Server started", "", " port=8080 env=prod");
    t.assert_eq("12-05 13:18:49.204  INFO   Server started              port=8080 env=prod\n", out);
}

fn test_long_message_overflow_single_space(t: goosetest::Test&) {
    var out: u8[>..] = [];
    let cfg = quill::Config { format: quill::Format.Pretty, msg_width: 4 };
    quill::compose_from_parts(out, cfg, quill::WARN, quill::Time.Off, "abcdef", "", " k=1");
    t.assert_eq("WARN   abcdef k=1\n", out);
}

fn test_no_trailing_spaces_without_fields(t: goosetest::Test&) {
    var out: u8[>..] = [];
    let cfg = quill::Config { format: quill::Format.Pretty };
    quill::compose_from_parts(out, cfg, quill::ERROR, quill::Time.Off, "failed", "", "");
    t.assert_eq("ERROR  failed\n", out);
}

fn test_codepoint_padding_utf8(t: goosetest::Test&) {
    var out: u8[>..] = [];
    let cfg = quill::Config { format: quill::Format.Pretty, msg_width: 5 };
    quill::compose_from_parts(out, cfg, quill::INFO, quill::Time.Off, "café", "", " k=1");
    t.assert_eq("INFO   café k=1\n", out);
}

struct Counted { n: i32 }
struct CounterField { value: Counted }
var formats: i64 = 0;
fn format(out: u8[>..]&, value: const Counted&) {
    formats += 1;
    format(out, value.n);
}

fn test_disabled_level_does_not_format(t: goosetest::Test&) {
    let log = quill::new();
    log.debug("disabled", CounterField { value: Counted { n: 1 } });
    t.assert_eq(0, formats);
}
