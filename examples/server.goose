import quill from "..";

struct Boot { port: i32, env: u8[..8] }
struct Cache { rate: u8[..8] }
struct Req { req_id: u8[..16] }
struct Retry { retry_in: u8[..8] }

fn main() {
    var log = quill::new(quill::Config { level: quill::DEBUG });
    log.info("Server started", Boot { port: 8080, env: "prod" });
    log.warn("Cache miss rate elevated", Cache { rate: "18.4%" });
    let req = log.with(Req { req_id: "9f2a1c" });
    req.error("Database timeout", Retry { retry_in: "5s" });
    log.with(Req { req_id: "77b0e4" }) { scoped => scoped.info("Handled"); };
    log.info("Cache warmed") { e =>
        e.int("entries", 4096);
        e.text("region", "eu-west");
    };
    quill::close(log);
}
