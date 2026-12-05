namespace async_test;
import goosetest;

fn test_drop_notice_uses_configured_format(t: goosetest::Test&) {
    var pretty: u8[>..] = [];
    let pretty_cfg = quill::Config {  format: quill::Format.Pretty, time: quill::Time.Off, color: quill::Color.Never };
    quill::compose_drop_notice(pretty, pretty_cfg, 7);
    t.assert_eq("WARN   quill dropped records       dropped=7\n", pretty);
    var logfmt: u8[>..] = [];
    let logfmt_cfg = quill::Config {  format: quill::Format.Logfmt, time: quill::Time.Off };
    quill::compose_drop_notice(logfmt, logfmt_cfg, 7);
    t.assert_eq("level=warn msg=\"quill dropped records\" dropped=7\n", logfmt);
    var json: u8[>..] = [];
    let json_cfg = quill::Config {  format: quill::Format.Json, time: quill::Time.Off };
    quill::compose_drop_notice(json, json_cfg, 7);
    t.assert_eq("{\"level\":\"warn\",\"msg\":\"quill dropped records\",\"dropped\":7}\n", json);
}
