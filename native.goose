namespace quill;
extern fn quill_isatty(fd: i32) -> i32;
extern fn quill_utc_offset_s(epoch_s: i64) -> i64;
extern fn quill_open_append(path: const u8[:]) -> i32;
extern fn quill_write(fd: i32, data: const u8[:]) -> i64;
extern fn quill_close(fd: i32) -> i32;
extern fn quill_file_size(fd: i32) -> i64;
extern fn quill_min_level() -> i64;
