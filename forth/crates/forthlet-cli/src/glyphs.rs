//! Glyph aliases: `:mint` becomes `▪`, `:Z` becomes `ℤ`, ... The table is
//! `input/glyphs.tsv`, shared with the browser (`pages/glyphs.js`), Emacs
//! (`input/forthlet-glyphs.el`) and Espanso (`input/espanso/forthlet.yml`).
//!
//! The REPL reads whole lines, so it expands each line on Enter; the
//! editors expand as you type. Because no alias is the start of another,
//! both give the same text.

/// The table, compiled in.
pub const TABLE: &str = include_str!("../../../../input/glyphs.tsv");

/// One alias: what to type, what it becomes, what it is.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Alias {
    pub alias: &'static str,
    pub glyph: &'static str,
    pub name: &'static str,
}

/// Every alias, in table order (`#` lines and blank lines skipped).
pub fn aliases() -> Vec<Alias> {
    TABLE
        .lines()
        .filter(|l| !l.is_empty() && !l.starts_with('#'))
        .filter_map(|l| {
            let mut f = l.split('\t');
            Some(Alias {
                alias: f.next()?,
                glyph: f.next()?,
                name: f.next().unwrap_or(""),
            })
        })
        .collect()
}

/// Replace every alias in `text` by its glyph, left to right.
pub fn expand(text: &str) -> String {
    let table = aliases();
    let mut out = String::with_capacity(text.len());
    let mut rest = text;
    'scan: while let Some(c) = rest.chars().next() {
        if c == ':' {
            for a in &table {
                if let Some(after) = rest.strip_prefix(a.alias) {
                    out.push_str(a.glyph);
                    rest = after;
                    continue 'scan;
                }
            }
        }
        out.push(c);
        rest = &rest[c.len_utf8()..];
    }
    out
}

/// The table as the REPL's `--glyphs` prints it.
pub fn listing() -> String {
    aliases()
        .iter()
        .map(|a| format!("{:<10} {}  {}\n", a.alias, a.glyph, a.name))
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Glyph back to alias, one character at a time (only for tests: the
    /// single-character aliases cover every glyph in examples/).
    fn contract(text: &str) -> String {
        let table = aliases();
        text.chars()
            .map(|c| {
                let s = c.to_string();
                match table.iter().find(|a| a.glyph == s) {
                    Some(a) => a.alias.to_string(),
                    None => s,
                }
            })
            .collect()
    }

    fn examples() -> Vec<(String, String)> {
        let dir = concat!(env!("CARGO_MANIFEST_DIR"), "/../../../examples");
        let mut v: Vec<_> = std::fs::read_dir(dir)
            .expect("examples/")
            .map(|e| e.unwrap().path())
            .filter(|p| p.extension().is_some_and(|x| x == "flt"))
            .map(|p| (p.display().to_string(), std::fs::read_to_string(&p).unwrap()))
            .collect();
        v.sort();
        assert!(v.len() > 5, "examples/*.flt not found");
        v
    }

    #[test]
    fn no_alias_starts_another() {
        let t = aliases();
        assert!(t.len() > 40);
        for a in &t {
            assert!(a.alias.starts_with(':') && a.alias.len() > 1, "{a:?}");
            for b in &t {
                if a.alias != b.alias {
                    assert!(
                        !b.alias.starts_with(a.alias),
                        "{} is the start of {}: it would expand before {} is typed",
                        a.alias,
                        b.alias,
                        b.alias
                    );
                }
            }
        }
    }

    #[test]
    fn aliases_and_glyphs_are_unique() {
        let t = aliases();
        for (i, a) in t.iter().enumerate() {
            for b in &t[i + 1..] {
                assert_ne!(a.alias, b.alias);
                assert_ne!(a.glyph, b.glyph, "{} and {}", a.alias, b.alias);
            }
        }
    }

    #[test]
    fn every_glyph_in_the_examples_can_be_typed() {
        let t = aliases();
        for (path, src) in examples() {
            for c in src.chars().filter(|c| !c.is_ascii()) {
                let s = c.to_string();
                assert!(
                    t.iter().any(|a| a.glyph == s),
                    "{path}: no alias for {c} (U+{:04X})",
                    c as u32
                );
            }
        }
    }

    #[test]
    fn typing_the_aliases_gives_the_examples_back() {
        for (path, src) in examples() {
            let typed = contract(&src);
            assert!(typed.is_ascii(), "{path}");
            assert_eq!(expand(&typed), src, "{path}");
        }
    }

    #[test]
    fn expansion_examples() {
        assert_eq!(expand(":mint Power :(n:::Z  e:::Z:) :maps :(p:::Z:)"),
                   "▪ Power ⎛nːℤ  eːℤ⎠ ───‣ ⎛pːℤ⎠");
        assert_eq!(expand("a :approx b :pm 5 %"), "a ≈ b ± 5 %");
        assert_eq!(expand("q , r :<- a :mx:_2 b"), "q , r ⟵ a ⋏₂ b");
        // Plain Forth is left alone.
        assert_eq!(expand(": SQ DUP * ; 7 SQ ."), ": SQ DUP * ; 7 SQ .");
        assert_eq!(expand(":unknown"), ":unknown");
    }

    #[test]
    fn the_listing_shows_every_alias() {
        assert_eq!(listing().lines().count(), aliases().len());
        assert!(listing().contains(":mint      ▪  mint a name"));
    }
}
