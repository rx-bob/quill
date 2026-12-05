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

fn with<B, T, F>(l: const LoggerOf<B>&, fields: T) {
    var child = l;
    append_ctx(child.ctx, child.truncated, child.cfg.format, fields);
    F(child);
}

fn widen<C, B>(l: const LoggerOf<B>&) -> LoggerOf<C> {
    var child = LoggerOf<C> { cfg: l.cfg, use_color: l.use_color, fd: l.fd, ctx: "", truncated: l.truncated, sink: l.sink };
    assert(child.ctx.cap >= l.ctx.cap);
    child.ctx.append(l.ctx);
    child
}
