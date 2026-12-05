import std;
import quill from "..";

thread_fn worker(log: quill::Logger) {
    for i in 10000 { log.info("line"); }
}

fn main() {
    var log = quill::new(quill::Config { output: quill::Output.File { path: "quill-concurrent.tmp" }, time: quill::Time.Off, format: quill::Format.Pretty });
    var ids: i64[>..] = [];
    for i in 8 { ids.push(thread_spawn(worker, log)); }
    for id in ids { thread_wait(id); }
    quill::close(log);
}
