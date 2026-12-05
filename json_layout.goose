namespace quill;
import os;

fn compose_json(out: u8[>..]&, cfg: const Config&, lvl: Level, time: Time, msg: u8[:], ctx: u8[:], fields: u8[:]) {
    out.push('{');
    match time {
        Off => {},
        _ => {
            let ns = match time { Fixed f => f.epoch_ns, _ => time_ns() };
            out.append("\"time\":\"");
            stamp_utc_rfc3339(out, ns);
            out.append("\",");
        },
    }
    out.append("\"level\":");
    append_json_string(out, level_lower(lvl));
    out.append(",\"msg\":");
    append_json_string(out, msg);
    out.append(ctx);
    out.append(fields);
    out.append("}\n");
}
