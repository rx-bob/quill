import std;
import quill from "..";

struct Req { req_id: u8[..16] }
thread_fn worker(log: quill::Logger) { log.error("worker"); }

fn main() {
    let log = quill::new(quill::Config { time: quill::Time.Off, format: quill::Format.Pretty });
    let child = log.with(Req { req_id: "9f2a1c" });
    assert(thread_wait(thread_spawn(worker, child)));
}
