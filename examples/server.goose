import std;
import os;
import quill from "..";

fn main() {
    print("isatty=", quill::quill_isatty(1));
    print("utc_offset_s=", quill::quill_utc_offset_s(time_ns() / 1000000000));
    print("min=", quill::quill_min_level());
}
