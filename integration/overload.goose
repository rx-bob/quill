import os;
import quill from "..";

struct Counter { seq: i32 }

fn main() {
    let log = quill::new(quill::Config {
        async: true, queue: 4, time: quill::Time.Off, format: quill::Format.Json,
    });
    for i in 100000 {
        log.info("load", Counter { seq: i as i32 });
    }
    // The test reader opens its side only after the producer finishes.
    write_file("produced", "ready");
    quill::close(log);
    quill::close(log);
}
