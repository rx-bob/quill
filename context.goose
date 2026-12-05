namespace quill;

// Reserve the longest marker, so either representation always fits.
let MARKER_RESERVE = 23;

fn append_marker<B>(ctx: B&, fmt: Format) {
    if fmt == Format.Json {
        if ctx.cap - ctx.len >= 23 { ctx.append(",\"quill_truncated\":true"); }
    } else {
        if ctx.cap - ctx.len >= 4 { ctx.append(" …"); }
    }
}

fn append_ctx<B, T>(ctx: B&, truncated: bool&, fmt: Format, c: const T&) {
    const for <N, A> in fields<T> {
        if !truncated {
            var tmp: u8[>..] = [];
            field(tmp, fmt, N, c.A);
            if ctx.len + tmp.len + MARKER_RESERVE <= ctx.cap {
                ctx.append(tmp);
            } else {
                append_marker(ctx, fmt);
                truncated = true;
            }
        }
    }
}
