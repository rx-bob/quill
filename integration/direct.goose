import quill from "..";
struct Fields { producer: i32, seq: i32 }

thread_fn writer(log: quill::Logger, producer: i32) {
    for seq in 10000 {
        log.info("line", Fields { producer: producer, seq: seq as i32 });
    }
}

fn main() {
    let log = quill::new(quill::Config { time: quill::Time.Off, format: quill::Format.Pretty });
    var ids: i64[>..] = [];
    for i in 8 { ids.push(thread_spawn(writer, log, i as i32)); }
    for id in ids { thread_wait(id); }
}
