namespace file_test;
import goosetest;
import os;

fn test_file_output_appends_lines(t: goosetest::Test&) {
    let path = "quill-file-test.tmp";
    delete_file(path);
    var log = quill::new(quill::Config { output: quill::Output.File { path: path }, time: quill::Time.Off });
    t.assert_true(log.fd >= 0);
    log.info("first");
    quill::close(log);
    var second = quill::new(quill::Config { output: quill::Output.File { path: path }, time: quill::Time.Off });
    second.info("second");
    quill::close(second);
    var content: u8[>..] = [];
    t.assert_true(read_file(path, content));
    t.assert_eq("level=info msg=first\nlevel=info msg=second\n", content);
    t.assert_true(delete_file(path));
}

fn test_unwritable_path_falls_back_to_stderr(t: goosetest::Test&) {
    var log = quill::new(quill::Config { output: quill::Output.File { path: "/no-such-directory/quill.log" } });
    t.assert_eq(-1, log.fd);
    t.assert_true(log.cfg.output == quill::Output.Stderr);
    quill::close(log);
}

fn test_close_twice_preserves_reused_descriptor(t: goosetest::Test&) {
    let path = "quill-close-test.tmp";
    delete_file(path);
    var log = quill::new(quill::Config { output: quill::Output.File { path: path } });
    quill::close(log);
    let fd = quill::quill_open_append(path);
    t.assert_true(fd >= 0);
    quill::close(log);
    t.assert_eq(1, quill::quill_write(fd, "x"));
    t.assert_eq(0, quill::quill_close(fd));
    t.assert_true(delete_file(path));
}

fn test_rotation_size_and_resume(t: goosetest::Test&) {
    delete_file("quill-rotate.tmp"); delete_file("quill-rotate.tmp.1"); delete_file("quill-rotate.tmp.2");
    let cfg = quill::Config { output: quill::Output.RotatingFile { path: "quill-rotate.tmp", max_bytes: 45, keep: 2, daily: false }, time: quill::Time.Off, format: quill::Format.Logfmt };
    var log = quill::new(cfg);
    log.info("first"); log.info("second");
    quill::close(log);
    var resumed = quill::new(cfg);
    resumed.info("third");
    quill::close(resumed);
    var current: u8[>..] = []; var previous: u8[>..] = [];
    t.assert_true(read_file("quill-rotate.tmp", current));
    t.assert_true(read_file("quill-rotate.tmp.1", previous));
    t.assert_eq("level=info msg=third\n", current);
    t.assert_eq("level=info msg=first\nlevel=info msg=second\n", previous);
    delete_file("quill-rotate.tmp"); delete_file("quill-rotate.tmp.1");
}

fn test_rotation_at_fixed_local_midnight(t: goosetest::Test&) {
    delete_file("quill-midnight.tmp"); delete_file("quill-midnight.tmp.1");
    var log = quill::new(quill::Config { output: quill::Output.RotatingFile { path: "quill-midnight.tmp", max_bytes: 10000, keep: 1, daily: true }, time: quill::Time.Fixed { epoch_ns: 86399000000000, utc_offset_s: 0 }, format: quill::Format.Logfmt });
    log.info("before");
    log.cfg.time = quill::Time.Fixed { epoch_ns: 86400000000000, utc_offset_s: 0 };
    log.info("after");
    quill::close(log);
    var current: u8[>..] = []; var previous: u8[>..] = [];
    t.assert_true(read_file("quill-midnight.tmp", current));
    t.assert_true(read_file("quill-midnight.tmp.1", previous));
    t.assert_eq("time=1970-01-02T00:00:00.000Z level=info msg=after\n", current);
    t.assert_eq("time=1970-01-01T23:59:59.000Z level=info msg=before\n", previous);
    delete_file("quill-midnight.tmp"); delete_file("quill-midnight.tmp.1");
}

fn test_rotating_defaults_and_newline_record(t: goosetest::Test&) {
    let output: quill::Output = quill::Output.RotatingFile { path: "quill-newline.tmp" };
    match output {
        RotatingFile f => { t.assert_eq(10485760, f.max_bytes); t.assert_eq(5, f.keep); t.assert_eq(false, f.daily); },
        _ => { t.fail("expected rotating file"); },
    }
    delete_file("quill-newline.tmp"); delete_file("quill-newline.tmp.1");
    var log = quill::new(quill::Config { output: quill::Output.RotatingFile { path: "quill-newline.tmp", max_bytes: 22, keep: 1 }, time: quill::Time.Off, format: quill::Format.Pretty });
    log.info("first");
    log.info("a\nb");
    quill::close(log);
    var current: u8[>..] = []; var previous: u8[>..] = [];
    t.assert_true(read_file("quill-newline.tmp", current));
    t.assert_true(read_file("quill-newline.tmp.1", previous));
    t.assert_eq("INFO   a\nb\n", current);
    t.assert_eq("INFO   first\n", previous);
    delete_file("quill-newline.tmp"); delete_file("quill-newline.tmp.1");
}

fn test_rotation_keeps_exactly_three_backups(t: goosetest::Test&) {
    delete_file("quill-retain.tmp"); delete_file("quill-retain.tmp.1"); delete_file("quill-retain.tmp.2"); delete_file("quill-retain.tmp.3"); delete_file("quill-retain.tmp.4");
    var log = quill::new(quill::Config { output: quill::Output.RotatingFile { path: "quill-retain.tmp", max_bytes: 1000, keep: 3 }, time: quill::Time.Off, format: quill::Format.Logfmt });
    for i in 300 { log.info("a complete line for rotation"); }
    quill::close(log);
    var a: u8[>..] = []; var b: u8[>..] = []; var c: u8[>..] = []; var d: u8[>..] = [];
    t.assert_true(read_file("quill-retain.tmp", a)); t.assert_true(read_file("quill-retain.tmp.1", b));
    t.assert_true(read_file("quill-retain.tmp.2", c)); t.assert_true(read_file("quill-retain.tmp.3", d));
    t.assert_true(a.len <= 1000 && b.len <= 1000 && c.len <= 1000 && d.len <= 1000);
    t.assert_eq(false, file_exists("quill-retain.tmp.4"));
    delete_file("quill-retain.tmp"); delete_file("quill-retain.tmp.1"); delete_file("quill-retain.tmp.2"); delete_file("quill-retain.tmp.3");
}
