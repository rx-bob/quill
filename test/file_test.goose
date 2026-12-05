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
