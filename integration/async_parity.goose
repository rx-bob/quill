import quill from "..";
struct Fields { n: i64, text: u8[..16] }
fn main() {
    for fmt in [quill::Format.Pretty, quill::Format.Logfmt, quill::Format.Json] {
        var direct = quill::new(quill::Config { output: quill::Output.File { path: "direct.tmp" }, format: fmt, color: quill::Color.Never, time: quill::Time.Fixed { epoch_ns: 1796473132007000000, utc_offset_s: 3600 } });
        var async = quill::new(quill::Config { output: quill::Output.File { path: "async.tmp" }, format: fmt, color: quill::Color.Never, time: quill::Time.Fixed { epoch_ns: 1796473132007000000, utc_offset_s: 3600 }, async: true });
        direct.info("hello world", Fields { n: 42, text: "a=b" });
        async.info("hello world", Fields { n: 42, text: "a=b" });
        quill::close(direct);
        quill::close(async);
    }
}
