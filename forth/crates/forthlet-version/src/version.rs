//! What this build calls itself: the startup banner, and the fuller report
//! that `forthlet -V` prints.
//!
//! The version is the release version in the repository's `VERSION` file
//! (read by `build.rs`), `YYYY.MMDD.N`: the release date and that day's
//! release number, from 0 (`2026.1025.0`).  January 5 is `2026.105.0` (no
//! leading zero, as when the version was Cargo's).  The crates keep a fixed
//! version, so a release changes only `VERSION`.  The build details come
//! from `build.rs`.

/// This Forth.s name.
pub const NAME: &str = "forthlet";

/// The release version (the repository's VERSION file, read by build.rs).
pub const VERSION: &str = env!("FORTHLET_VERSION");

/// The startup banner.
pub const BANNER: &str = concat!("Forthlet Forth ", env!("FORTHLET_VERSION"));

pub const REPOSITORY: &str = "https://github.com/sw-vibe-coding/forthlet";
pub const COPYRIGHT: &str = "Copyright (c) 2026 Michael A Wright";
pub const LICENSE: &str = "MIT; host code from reva-fork (MIT)";

/// Build host, short commit and time, from `build.rs` (`unknown` if git
/// or the clock were not available).
pub const BUILD_HOST: &str = env!("FORTHLET_BUILD_HOST");
pub const BUILD_COMMIT: &str = env!("FORTHLET_BUILD_COMMIT");
pub const BUILD_TIMESTAMP: &str = env!("FORTHLET_BUILD_TIMESTAMP");

/// The report's lines, without line ends.
pub fn lines() -> Vec<String> {
    vec![
        format!("{NAME} {VERSION}"),
        COPYRIGHT.into(),
        format!("License: {LICENSE}"),
        format!("Repository: {REPOSITORY}"),
        String::new(),
        "Build Information:".into(),
        format!("  Host: {BUILD_HOST}"),
        format!("  Commit: {BUILD_COMMIT}"),
        format!("  Timestamp: {BUILD_TIMESTAMP}"),
    ]
}

/// The report as text, each line ended with `\n`.
pub fn info() -> String {
    lines().iter().map(|l| format!("{l}\n")).collect()
}

/// The same facts as fields, one `key\tvalue` line each, for pages and
/// other programs (the web page's footer): `name`, `version`, `copyright`,
/// `license`, `repository`, `build_host`, `build_commit`, `build_time`.
pub fn fields() -> String {
    [
        ("name", NAME),
        ("version", VERSION),
        ("copyright", COPYRIGHT),
        ("license", LICENSE),
        ("repository", REPOSITORY),
        ("build_host", BUILD_HOST),
        ("build_commit", BUILD_COMMIT),
        ("build_time", BUILD_TIMESTAMP),
    ]
    .iter()
    .map(|(k, v)| format!("{k}\t{v}\n"))
    .collect()
}
