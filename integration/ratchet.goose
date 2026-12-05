import std;
import quill from "..";
struct F { value: i32 }
thread_fn first(log: quill::Logger) { log.info("abcdefghijklmnopqrstuvwxyz123456789"); }
thread_fn second(log: quill::Logger) { log.info("short", F { value: 1 }); }
fn main() {
    var log = quill::new(quill::Config { output: quill::Output.File { path: "ratchet-test.tmp" }, format: quill::Format.Pretty, time: quill::Time.Off, align: quill::Align.Ratchet, async: true });
    assert(thread_wait(thread_spawn(first, log)));
    assert(thread_wait(thread_spawn(second, log)));
    quill::close(log);
}
