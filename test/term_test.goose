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

