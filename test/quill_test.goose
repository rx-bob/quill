namespace quill_test;

import goosetest;

fn test_config_defaults(t: goosetest::Test&) {
    let l = quill::new();
    t.assert_eq(quill::INFO, l.cfg.level);
    let defaults = quill::Config { .. };
    t.assert_eq(quill::resolve_format_with(defaults, quill::quill_isatty(1) != 0), l.cfg.format);
    t.assert_true(l.cfg.output == quill::Output.Stdout);
    t.assert_true(l.cfg.align == quill::Align.Fixed);
    t.assert_eq(28, l.cfg.msg_width);
    t.assert_eq(-1, l.fd);
    t.assert_eq(0, l.ctx.len);
    let custom = quill::new(quill::Config { level: quill::DEBUG });
    t.assert_eq(quill::DEBUG, custom.cfg.level);
    t.assert_eq(28, custom.cfg.msg_width);
}

fn test_enabled_respects_runtime_level(t: goosetest::Test&) {
    for threshold in 0..6 {
        let l = quill::new(quill::Config { level: threshold as u8 });
        for candidate in 0..5 {
            t.assert_eq(candidate >= threshold, l.enabled(candidate as u8));
        }
    }
}

fn test_level_names(t: goosetest::Test&) {
    t.assert_eq("TRACE", quill::level_name(quill::TRACE));
    t.assert_eq("DEBUG", quill::level_name(quill::DEBUG));
    t.assert_eq("INFO", quill::level_name(quill::INFO));
    t.assert_eq("WARN", quill::level_name(quill::WARN));
    t.assert_eq("ERROR", quill::level_name(quill::ERROR));
}
