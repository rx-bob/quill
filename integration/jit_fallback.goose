import quill from "..";
fn main() {
    let a = quill::new(quill::Config { async: true, time: quill::Time.Off });
    let b = quill::new(quill::Config { async: true, time: quill::Time.Off });
    a.info("first");
    b.info("second");
}
