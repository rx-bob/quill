namespace quill;
import config;
import native;

fn output_is_tty(cfg: const Config&) -> bool {
    match cfg.output {
        Stdout => quill_isatty(1) != 0,
        Stderr => quill_isatty(2) != 0,
        _ => false,
    }
}

fn resolve_format_with(cfg: const Config&, is_tty: bool) -> Format {
    if cfg.format != Format.Auto { return cfg.format; }
    match cfg.output {
        Stdout, Stderr => if is_tty { Format.Pretty } else { Format.Logfmt },
        _ => Format.Logfmt,
    }
}

fn resolve_format(cfg: const Config&) -> Format {
    if cfg.format != Format.Auto { return cfg.format; }
    resolve_format_with(cfg, output_is_tty(cfg))
}

