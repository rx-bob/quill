namespace quill;

fn with<B, T>(l: const LoggerOf<B>&, fields: T) -> LoggerOf<B> {
    var child = l;
    append_ctx(child.ctx, child.truncated, child.cfg.format, fields);
    child
}

fn at_level<B>(l: const LoggerOf<B>&, lvl: Level) -> LoggerOf<B> {
    var child = l;
    if lvl > child.cfg.level { child.cfg.level = lvl; }
    child
}
