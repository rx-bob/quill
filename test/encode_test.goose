namespace encode_test;

import goosetest;

struct Scalars { a: i8, b: i16, c: i32, d: i64, e: u8, f: u16, g: u32, h: u64, i: f32, j: f64, k: bool }
struct Strings { space: u8[..32], equal: u8[..8], quote: u8[..8], slash: u8[..8], newline: u8[..8], tab: u8[..8], control: u8[..8], empty: u8[..8], utf8: u8[..16], bare: u8[..8] }
struct Options { none: i64?, some: i64?, text: u8[..16]? }
struct Inner { a: i32, b: i32 }
struct Custom { n: i32 }
fn format(out: u8[>..]&, value: Custom) { format(out, "custom ", value.n); }
struct Wrapper { inner: Inner, custom: Custom }
struct Ordered { z: i32, a: i32, m: i32 }
struct Empty {}

fn test_scalars_unquoted(t: goosetest::Test&) {
    let fields = Scalars { a: -1, b: -2, c: -3, d: -4, e: 5, f: 6, g: 7, h: 8, i: 1.5, j: 2.5, k: true };
    var out: u8[>..] = [];
    quill::walk(out, quill::Format.Pretty, fields);
    t.assert_true(out == " a=-1 b=-2 c=-3 d=-4 e=5 f=6 g=7 h=8 i=1.5 j=2.5 k=true", "scalar fields");
}

fn test_string_quoting_rules(t: goosetest::Test&) {
    let fields = Strings { space: "hello world", equal: "a=b", quote: "a\"b", slash: "a\\b", newline: "a\nb", tab: "a\tb", control: "a\x01b", empty: "", utf8: "naïve", bare: "18.4%" };
    var out: u8[>..] = [];
    quill::walk(out, quill::Format.Logfmt, fields);
    t.assert_true(out == " space=\"hello world\" equal=\"a=b\" quote=\"a\\\"b\" slash=\"a\\\\b\" newline=\"a\\nb\" tab=\"a\\tb\" control=\"a\\x01b\" empty=\"\" utf8=naïve bare=18.4%", "string escaping");
}

fn test_optional_null_and_value(t: goosetest::Test&) {
    let number: i64      = 42;
    let text:   u8[..16] = "hello world";
    let fields = Options { none: null, some: number, text: text };
    var out: u8[>..] = [];
    quill::walk(out, quill::Format.Pretty, fields);
    t.assert_true(out == " none=null some=42 text=\"hello world\"", "optional values");
}

fn test_nested_struct_and_format_overload(t: goosetest::Test&) {
    let fields = Wrapper { inner: Inner { a: 1, b: 2 }, custom: Custom { n: 9 } };
    var out: u8[>..] = [];
    quill::walk(out, quill::Format.Pretty, fields);
    t.assert_eq(" inner=\"encode_test::Inner { 1, 2 }\" custom=\"custom 9\"", out);
}

fn test_field_order_is_declaration_order(t: goosetest::Test&) {
    let fields = Ordered { z: 1, a: 2, m: 3 };
    var out: u8[>..] = [];
    quill::walk(out, quill::Format.Pretty, fields);
    t.assert_true(out == " z=1 a=2 m=3", "declaration order");
    let empty = Empty {};
    quill::walk(out, quill::Format.Pretty, empty);
    t.assert_true(out == " z=1 a=2 m=3", "empty struct");
}

fn test_logfmt_quotes_delete_control(t: goosetest::Test&) {
    var out: u8[>..] = [];
    let value = "a\x7fb";
    quill::value_kv(out, value);
    t.assert_eq("\"a\\x7Fb\"", out);
}
