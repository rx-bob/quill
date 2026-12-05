namespace machine_test;
import goosetest;
import quill.machine;
import quill.config;

fn test_rfc3339_utc_golden(t: goosetest::Test&) {
    var out: u8[>..] = [];
    quill::stamp_utc_rfc3339(out, 0);
    t.assert_eq("1970-01-01T00:00:00.000Z", out);
    var later: u8[>..] = [];
    quill::stamp_utc_rfc3339(later, 1796473132007000000);
    t.assert_eq("2026-12-05T12:18:52.007Z", later);
    var earlier: u8[>..] = [];
    quill::stamp_utc_rfc3339(earlier, -1);
    t.assert_eq("1969-12-31T23:59:59.999Z", earlier);
}

fn test_logfmt_golden_with_ctx_and_fields(t: goosetest::Test&) {
    var out: u8[>..] = [];
    let cfg = quill::Config { .. };
    quill::compose_logfmt(out, cfg, quill::ERROR, quill::Time.Fixed { epoch_ns: 1796473132007000000, utc_offset_s: 3600 }, "Database timeout", " req_id=9f2a1c", " retry_in=5s");
    t.assert_eq("time=2026-12-05T12:18:52.007Z level=error msg=\"Database timeout\" req_id=9f2a1c retry_in=5s\n", out);
}

fn test_logfmt_time_off(t: goosetest::Test&) {
    var out: u8[>..] = [];
    let cfg = quill::Config { .. };
    quill::compose_logfmt(out, cfg, quill::INFO, quill::Time.Off, "ok", "", "");
    t.assert_eq("level=info msg=ok\n", out);
}

fn test_rfc3339_minimum_i64(t: goosetest::Test&) {
    let min: i64 = -9223372036854775807 - 1;
    var out: u8[>..] = [];
    quill::stamp_utc_rfc3339(out, min);
    t.assert_eq("1677-09-21T00:12:43.145Z", out);
}
