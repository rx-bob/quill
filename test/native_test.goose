namespace native_test;
import goosetest;
import os;

fn test_utc_offset_is_whole_minutes(t: goosetest::Test&) {
    let offset = quill::quill_utc_offset_s(time_ns() / 1000000000);
    t.assert_eq(0, offset % 60);
    t.assert_eq(true, offset >= -50400 && offset <= 50400);
}

fn test_open_write_size_close(t: goosetest::Test&) {
    let path = "quill-native-test.tmp";
    delete_file(path);
    let fd = quill::quill_open_append(path);
    t.assert_eq(true, fd >= 0);
    if fd < 0 { return; }
    t.assert_eq(12, quill::quill_write(fd, "hello world\n"));
    t.assert_eq(12, quill::quill_file_size(fd));
    t.assert_eq(0, quill::quill_close(fd));
    t.assert_eq(true, delete_file(path));
}

fn test_min_level_default_zero(t: goosetest::Test&) {
    t.assert_eq(0, quill::quill_min_level());
}
