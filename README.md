# quill

A structured logger for Goose on macOS and Linux. Each call writes one complete line. Pretty output aligns level names and messages, and typed structs supply fields in declaration order.

```goose
import quill from "..";

struct Boot { port: i32, env: u8[..8] }

fn main() {
    let log = quill::new(quill::Config { level: quill::DEBUG });
    log.info("Server started", Boot { port: 8080, env: "prod" });
}
```

Run the example with `goose run examples/server.goose` and the unit tests with `goosetest test --project .`. Set the compile-time severity floor with `goose build -D QUILL_MIN_LEVEL=3 examples/server.goose` to retain WARN and ERROR.
