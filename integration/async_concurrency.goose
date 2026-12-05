import std;
import quill from "..";

struct Sequence { producer: i32, index: i32 }
thread_fn producer(log: quill::Logger, id: i32) {
    for i in 25000 { log.info("line", Sequence { producer: id, index: i as i32 }); }
}
fn main() {
    var a = quill::new(quill::Config { async: true, queue: 100000, output: quill::Output.File { path: "quill-async-a.tmp" }, format: quill::Format.Logfmt, time: quill::Time.Off });
    var b = quill::new(quill::Config { async: true, output: quill::Output.File { path: "quill-async-b.tmp" }, format: quill::Format.Logfmt, time: quill::Time.Off });
    var ids: i64[>..] = [];
    for i in 4 { ids.push(thread_spawn(producer, a, i as i32)); }
    b.info("separate");
    for id in ids { thread_wait(id); }
    quill::close(a);
    quill::close(b);
}
