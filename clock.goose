namespace quill;
import os;
import config;
import native;

// Goose module globals are private to each thread program.
var off_hour:       i64  = 0;
var off_s:          i64  = 0;
var off_valid:      bool = false;
var offset_lookups: i64  = 0;

fn cached_offset(seconds: i64) -> i64 {
    let hour = floor_div(seconds, 3600);
    if !off_valid || off_hour != hour {
        off_s = quill_utc_offset_s(seconds);
        off_hour = hour;
        off_valid = true;
        offset_lookups += 1;
    }
    off_s
}

// Correct truncating integer division for dates before the epoch.
fn floor_div(a: i64, b: i64) -> i64 {
    let q = a / b;
    if a < 0 && a % b != 0 { q - 1 } else { q }
}

fn now(t: Time) -> i64, i64 {
    match t {
        Fixed f => { return f.epoch_ns, f.utc_offset_s; },
        Off => { return 0, 0; },
        Default => {
            let ns = time_ns();
            let seconds = floor_div(ns, 1000000000);
            return ns, cached_offset(seconds);
        },
    }
}

// Gregorian civil date from days since 1970-01-01, by Howard Hinnant.
fn civil_from_days(days: i64) -> i64, i64, i64 {
    let z = days + 719468;
    let era = floor_div(z, 146097);
    let doe = z - era * 146097;
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    var year = yoe + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let day = doy - (153 * mp + 2) / 5 + 1;
    let month = if mp < 10 { mp + 3 } else { mp - 9 };
    if month <= 2 { year += 1; }
    return year, month, day;
}

fn stamp_local(out: u8[>..]&, t: Time) {
    match t { Off => { return; }, _ => {} }
    let ns, offset = now(t);
    let seconds = floor_div(ns, 1000000000);
    let millis = (ns % 1000000000) / 1000000;
    let local = seconds + offset;
    let days = floor_div(local, 86400);
    let day_seconds = local - days * 86400;
    let year, month, day = civil_from_days(days);
    format_int(out, month, 10, 2, '0');
    format(out, "-");
    format_int(out, day, 10, 2, '0');
    format(out, " ");
    format_int(out, day_seconds / 3600, 10, 2, '0');
    format(out, ":");
    format_int(out, day_seconds / 60 % 60, 10, 2, '0');
    format(out, ":");
    format_int(out, day_seconds % 60, 10, 2, '0');
    format(out, ".");
    format_int(out, millis, 10, 3, '0');
}
