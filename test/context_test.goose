namespace context_test;
import goosetest;

struct Request { req_id: u8[..16] }
struct Many { first: u8[..16], second: u8[..16], third: u8[..16] }
struct Unicode { short: u8[..8], long: u8[..32] }

fn test_append_fits(t: goosetest::Test&) {
    var ctx: u8[..128] = "";
    var truncated = false;
    let req = Request { req_id: "9f2a1c" };
    quill::append_ctx(ctx, truncated, quill::Format.Pretty, req);
    t.assert_eq(" req_id=9f2a1c", ctx);
    t.assert_false(truncated);
}

fn test_truncates_at_field_boundary_with_marker(t: goosetest::Test&) {
    var ctx: u8[..40] = "";
    var truncated = false;
    let f = Many { first: "a", second: "b", third: "c" };
    quill::append_ctx(ctx, truncated, quill::Format.Pretty, f);
    t.assert_eq(" first=a second=b …", ctx);
    t.assert_true(truncated);
}

fn test_marker_not_repeated(t: goosetest::Test&) {
    var ctx: u8[..40] = "";
    var truncated = false;
    let f = Many { first: "a", second: "b", third: "c" };
    quill::append_ctx(ctx, truncated, quill::Format.Pretty, f);
    let req = Request { req_id: "9f2a1c" };
    quill::append_ctx(ctx, truncated, quill::Format.Pretty, req);
    t.assert_eq(" first=a second=b …", ctx);
}

fn test_utf8_never_split(t: goosetest::Test&) {
    var ctx: u8[..40] = "";
    var truncated = false;
    let f = Unicode { short: "naïve", long: "éééééééé" };
    quill::append_ctx(ctx, truncated, quill::Format.Pretty, f);
    t.assert_eq(" short=naïve …", ctx);
}

fn test_tiny_context_does_not_overflow(t: goosetest::Test&) {
    var ctx: u8[..2] = "";
    var truncated = false;
    let req = Request { req_id: "9f2a1c" };
    quill::append_ctx(ctx, truncated, quill::Format.Pretty, req);
    t.assert_true(truncated);
    t.assert_eq("", ctx);
}
