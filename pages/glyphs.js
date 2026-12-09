// glyphs.js: type `:mint` and get ▪, as Espanso would. The table is
// input/glyphs.tsv (copied here by scripts/build-web.sh), shared with the
// CLI REPL, Emacs and Espanso. No alias is the start of another, so an
// alias expands the moment it is complete. Backspace right after an
// expansion puts the alias back.

/** Parse glyphs.tsv into [{ alias, glyph, name }]. */
export function parseTable(text) {
  return text
    .split("\n")
    .filter((l) => l && !l.startsWith("#"))
    .map((l) => {
      const [alias, glyph, name = ""] = l.split("\t");
      return { alias, glyph, name };
    })
    .filter((a) => a.alias && a.glyph);
}

/** Replace every alias in `text`, left to right (what the CLI REPL does). */
export function expand(table, text) {
  let out = "";
  let i = 0;
  scan: while (i < text.length) {
    if (text[i] === ":") {
      for (const a of table) {
        if (text.startsWith(a.alias, i)) {
          out += a.glyph;
          i += a.alias.length;
          continue scan;
        }
      }
    }
    out += text[i++];
  }
  return out;
}

/** The alias that `before` (text up to the caret) ends with, if any. */
export function completed(table, before) {
  return table.find((a) => before.endsWith(a.alias));
}

/** Expand aliases in a text <input> or <textarea> as they are typed. */
export function attach(el, table) {
  let last = null; // { at, alias, glyph }: the expansion Backspace undoes

  const replace = (from, to, text) => {
    el.setRangeText(text, from, to, "end");
  };

  el.addEventListener("input", (e) => {
    const caret = el.selectionStart;
    if (e.inputType === "insertFromPaste" || e.inputType === "insertFromDrop") {
      const v = expand(table, el.value);
      if (v !== el.value) {
        const tail = el.value.length - caret;
        el.value = v;
        el.selectionStart = el.selectionEnd = v.length - tail;
      }
      last = null;
      return;
    }
    if (!e.inputType?.startsWith("insert")) return;
    const a = completed(table, el.value.slice(0, caret));
    if (!a) return;
    const at = caret - a.alias.length;
    replace(at, caret, a.glyph);
    last = { at, alias: a.alias, glyph: a.glyph };
  });

  el.addEventListener("keydown", (e) => {
    if (e.key === "Backspace" && last && el.selectionStart === el.selectionEnd) {
      const end = last.at + last.glyph.length;
      if (el.selectionStart === end && el.value.slice(last.at, end) === last.glyph) {
        e.preventDefault();
        replace(last.at, end, last.alias);
        last = null;
        return;
      }
    }
    if (e.key.length === 1 || e.key === "Backspace" || e.key === "Delete") last = null;
  });
  el.addEventListener("blur", () => (last = null));
}

/** Insert `text` at the caret of `el` (the glyph list's buttons). */
export function insert(el, text) {
  el.focus();
  el.setRangeText(text, el.selectionStart, el.selectionEnd, "end");
}
