import quill from "..";

struct Boot { port: i32, env: u8[..8] }
struct Req { req_id: u8[..16] }
struct Retry { retry_in: u8[..8] }

fn main() {
    let log = quill::new(quill::Config { level: quill::DEBUG, format: quill::Format.Pretty });
    log.info("Server started", Boot { port: 8080, env: "prod" });
    let req = log.with(Req { req_id: "9f2a1c" });
    req.error("Database timeout", Retry { retry_in: "5s" });
}
