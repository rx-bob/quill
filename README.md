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

## File output and shutdown

`Output.File { path: "app.log" }` opens the file for append. Rotating files use a dedicated sink. The default rotation limit is 10 MiB with five backups and daily rotation disabled.

```goose
let log = quill::new(quill::Config {
    output: quill::Output.RotatingFile { path: "app.log" },
});
log.info("Service ready");
quill::close(log);
```

Set `max_bytes`, `keep`, and `daily` on `RotatingFile` to change the policy. The sink rolls over before writing a record that would cross the byte threshold or the local day boundary. A record larger than the threshold occupies its own file. Backups are numbered from `.1` (newest) through the retention limit.

Set `async: true` to give a stdout, stderr, or append-only logger its own bounded sink. Producers encode each event before enqueueing. In pretty mode the sink applies ratchet padding in queue order across all producers. Each sink reserves a 32 MiB byte arena and up to `Config.queue` record slots (8,192 by default). A record larger than the arena counts as a drop. When either limit is reached, quill counts drops for each producer and emits a WARN record before that producer’s next accepted event. After joining all producers, call `quill::close` on the owning logger to drain accepted records, report outstanding drops, and release the output. Copies, including scoped children, share the owner's sink and descriptor. Their lifetime ends when the owner closes. Under `goose run`, quill writes synchronously and prints the fallback notice once.

On Linux, after an idle asynchronous sink wakes, its worker waits 500 microseconds before draining so producers can accumulate a batch. This can add about 500 microseconds to delivery of an isolated record, plus scheduler delay. The worker does not hold the producer mutex while waiting; close still drains accepted records and may wait for that interval. macOS and synchronous sinks do not use this delay.


## Verification

Run the unit suite and the built integration checks from the package directory.

```sh
goosetest test --project .
for check in integration/check_*.py; do python3 "$check" || exit 1; done
```
