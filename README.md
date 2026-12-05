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

Contexts are copied into child loggers and encoded once. The parent stays unchanged:

```goose
let request = log.with(Req { req_id: "9f2a1c" });
request.error("Database timeout");
log.with(Req { req_id: "77b0e4" }) { scoped =>
    scoped.info("Handled");
};
let wide = quill::widen<u8[..512]>(request);
```

The default context capacity is 128 bytes. When full, quill keeps complete fields and adds a truncation marker; subsequent context fields are dropped. `widen` copies the context into a larger inline buffer. `at_level` returns a copy whose threshold can only increase.

Use the block form for runtime fields. Quill calls the block only when the level is enabled.

```goose
log.info("Cache warmed") { e =>
    e.int("entries", 4096);
    e.text("region", "eu-west");
};
```

Set `format` to `Format.Pretty`, `Format.Logfmt`, or `Format.Json` to select an output format. By default, terminals receive pretty output and pipes and files receive logfmt. Pretty output honors `NO_COLOR` and supports fixed or ratcheting message columns.

Async output uses a separate bounded native sink per logger. Formatting and
ratchet alignment run on each producer before enqueueing, so ratchet width is
per producer thread. Close the owning logger after all its copies stop logging;
closing a copy does not invalidate other copies safely. The JIT runs async
configurations synchronously and prints a notice.
