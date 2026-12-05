import std;
import quill from "..";
struct Sequence { producer: i32, index: i32 }
thread_fn producer(log: quill::Logger, id: i32) {
    for i in 1000 { log.info("line", Sequence { producer: id, index: i as i32 }); }
}
fn main() {
    var log = quill::new(quill::Config { output: quill::Output.RotatingFile { path: "rotation.log", max_bytes: 4096, keep: 60, daily: false }, format: quill::Format.Logfmt, time: quill::Time.Off });
    var ids: i64[>..] = [];
    for i in 4 { ids.push(thread_spawn(producer, log, i as i32)); }
    for id in ids { thread_wait(id); }
    quill::close(log);
}
