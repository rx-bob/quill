# quill

A POSIX structured logger for Goose (macOS and Linux). The package is under development; the native shim and package scaffold are available.

Run the native example and unit tests:

```sh
goose run examples/server.goose
goosetest test --project .
```

Set the compile-time minimum level with `-D QUILL_MIN_LEVEL=N` when running or building a program.
