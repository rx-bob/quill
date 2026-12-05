namespace clock_test;
import goosetest;
import quill.clock;
import quill.config;

fn assert_date(t: goosetest::Test&, days: i64, year: i64, month: i64, day: i64) {
    let y, m, d = quill::civil_from_days(days);
    t.assert_eq(year, y);
    t.assert_eq(month, m);
    t.assert_eq(day, d);
}

fn assert_stamp(t: goosetest::Test&, ns: i64, offset: i64, expected: const u8[:]) {
    var out: u8[>..] = [];
    quill::stamp_local(out, quill::Time.Fixed { epoch_ns: ns, utc_offset_s: offset });
    t.assert_eq(expected, out);
}

fn test_civil_from_days_known_dates(t: goosetest::Test&) {
    assert_date(t, 0, 1970, 1, 1);
    assert_date(t, 11016, 2000, 2, 29);
    assert_date(t, 20792, 2026, 12, 5);
    assert_date(t, 21243, 2028, 2, 29);
    assert_date(t, -719529, -1, 12, 31);
}

fn test_stamp_local_fixed_clock(t: goosetest::Test&) {
    assert_stamp(t, 1796473132007000000, 3600, "12-05 13:18:52.007");
    assert_stamp(t, 1835395200000000000, 0, "02-29 00:00:00.000");
    assert_stamp(t, 1798761599999000000, 0, "12-31 23:59:59.999");
    assert_stamp(t, -1, 0, "12-31 23:59:59.999");
}

fn test_offset_day_rollover_both_directions(t: goosetest::Test&) {
    assert_stamp(t, 1796513400000000000, -18000, "12-05 18:30:00.000");
    assert_stamp(t, 1796513400000000000, 7200, "12-06 01:30:00.000");
    assert_stamp(t, 1796434200000000000, -18000, "12-04 20:30:00.000");
}

fn test_time_off_writes_nothing(t: goosetest::Test&) {
    var out: u8[>..] = [];
    format(out, "prefix");
    quill::stamp_local(out, quill::Time.Off);
    t.assert_eq("prefix", out);
}

fn test_offset_cache_one_lookup_per_hour(t: goosetest::Test&) {
    quill::off_valid = false;
    let before = quill::offset_lookups;
    quill::cached_offset(1796472000);
    quill::cached_offset(1796472001);
    quill::cached_offset(1796475599);
    t.assert_eq(before + 1, quill::offset_lookups);
    quill::cached_offset(1796475600);
    t.assert_eq(before + 2, quill::offset_lookups);
}

fn test_stamp_minimum_i64(t: goosetest::Test&) {
    let min: i64 = -9223372036854775807 - 1;
    assert_stamp(t, min, 0, "09-21 00:12:43.145");
}
