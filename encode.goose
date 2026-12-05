namespace quill;
import math;

// Each field is specialized at compile time, leaving no runtime reflection.
fn walk<T>(out: u8[>..]&, fmt: Format, f: const T&) {
    const for <N, A> in fields<T> { field(out, fmt, N, f.A); }
}

fn field<V>(out: u8[>..]&, fmt: Format, key: u8[:], v: const V&) {
    if fmt == Format.Json {
        out.push(',');
        append_json_string(out, key);
        out.push(':');
        value_json(out, v);
        return;
    }
    out.push(' ');
    out.append(key);
    out.push('=');
    value_kv(out, v);
}

fn field<V>(out: u8[>..]&, fmt: Format, key: u8[:], v: V?) {
    if fmt == Format.Json {
        out.push(',');
        append_json_string(out, key);
        out.push(':');
        value_json(out, v);
        return;
    }
    out.push(' ');
    out.append(key);
    out.push('=');
    value_kv(out, v);
}

fn value_kv<V>(out: u8[>..]&, v: const V&) {
    const if same<V, i8> || same<V, i16> || same<V, i32> || same<V, i64> ||
             same<V, u8> || same<V, u16> || same<V, u32> || same<V, u64> ||
             same<V, f32> || same<V, f64> || same<V, bool> {
        format(out, v);
    } else {
        var text: u8[>..] = [];
        format(text, v);
        if needs_quote(text) { append_quoted(out, text); }
        else { out.append(text); }
    }
}

fn value_kv<V>(out: u8[>..]&, v: V?) {
    if v { value_kv(out, v); }
    else { out.append("null"); }
}

fn needs_quote(s: u8[:]) -> bool {
    if s.len == 0 { return true; }
    for c in s {
        if c <= 0x20 || c == 0x7f || c == '=' || c == '"' || c == '\\' { return true; }
    }
    false
}

fn append_quoted(out: u8[>..]&, s: u8[:]) {
    let hex = "0123456789ABCDEF";
    out.push('"');
    for c in s {
        if c == '"' { out.append("\\\""); }
        else if c == '\\' { out.append("\\\\"); }
        else if c == '\n' { out.append("\\n"); }
        else if c == '\r' { out.append("\\r"); }
        else if c == '\t' { out.append("\\t"); }
        else if c < 0x20 || c == 0x7f {
            out.append("\\x");
            out.push(hex[c >> 4]);
            out.push(hex[c & 0x0f]);
        } else { out.push(c); }
    }
    out.push('"');
}

fn value_json<V>(out: u8[>..]&, v: const V&) {
    const if same<V, f32> || same<V, f64> {
        if is_nan(v) || is_inf(v) {
            var text: u8[>..] = [];
            format(text, v);
            append_json_string(out, text);
        } else { format(out, v); }
    } else const if same<V, i8> || same<V, i16> || same<V, i32> || same<V, i64> ||
                    same<V, u8> || same<V, u16> || same<V, u32> || same<V, u64> || same<V, bool> {
        format(out, v);
    } else {
        var text: u8[>..] = [];
        format(text, v);
        append_json_string(out, text);
    }
}

fn value_json<V>(out: u8[>..]&, v: V?) {
    if v { value_json(out, v); }
    else { out.append("null"); }
}

fn append_json_string(out: u8[>..]&, s: u8[:]) {
    let hex = "0123456789ABCDEF";
    out.push('"');
    for c in s {
        if c == '"' { out.append("\\\""); }
        else if c == '\\' { out.append("\\\\"); }
        else if c == '\n' { out.append("\\n"); }
        else if c == '\r' { out.append("\\r"); }
        else if c == '\t' { out.append("\\t"); }
        else if c == 8 { out.append("\\b"); }
        else if c == 12 { out.append("\\f"); }
        else if c < 0x20 {
            out.append("\\u00");
            out.push(hex[c >> 4]);
            out.push(hex[c & 0x0f]);
        } else { out.push(c); }
    }
    out.push('"');
}
