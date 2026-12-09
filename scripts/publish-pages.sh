#!/usr/bin/env bash
# publish-pages.sh -- publish pages/ to the gh-pages branch (GitHub Pages:
# Settings -> Pages -> Deploy from a branch, gh-pages, / (root)).
#
#   scripts/publish-pages.sh            build, commit to gh-pages, push
#   scripts/publish-pages.sh --no-push  build and commit only
#
# The gh-pages branch holds only the built site; each publish is one
# commit naming the main commit it was built from.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
push=1
[ "${1:-}" = --no-push ] && push=0

if [ -n "$(git status --porcelain -- pages forth)" ]; then
  echo "publish-pages: pages/ or forth/ has uncommitted changes; commit first" >&2
  exit 1
fi
scripts/build-web.sh
src=$(git rev-parse --short HEAD)

tmp=$(mktemp -d)
trap 'git worktree remove --force "$tmp/site" 2>/dev/null || true; rm -rf "$tmp"' EXIT
git fetch -q origin gh-pages 2>/dev/null || true
if git show-ref -q --verify refs/remotes/origin/gh-pages; then
  git worktree add -q -B gh-pages "$tmp/site" origin/gh-pages
else
  git worktree add -q --orphan -b gh-pages "$tmp/site"
fi
find "$tmp/site" -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
# The site: everything in pages/ except expected-output files.
(cd pages && find . -type f ! -name '*.out' ! -name .gitignore -print0 |
  xargs -0 -I{} rsync -R {} "$tmp/site/")
touch "$tmp/site/.nojekyll"
# Stamp the version on the page's own files (app.js reads it and adds it
# to everything it fetches), so browsers do not mix cached and new files.
sed -i.bak -e "s|href=\"style.css\"|href=\"style.css?v=$src\"|" -e "s|src=\"app.js\"|src=\"app.js?v=$src\"|" "$tmp/site/index.html"
rm -f "$tmp/site/index.html.bak"
git -C "$tmp/site" add -A
if git -C "$tmp/site" diff --cached --quiet; then
  echo "publish-pages: no changes"
  exit 0
fi
git -C "$tmp/site" commit -q -m "Publish live demo from main $src"
if [ $push = 1 ]; then
  git -C "$tmp/site" push -q origin gh-pages
  echo "publish-pages: pushed; https://sw-vibe-coding.github.io/forthlet/"
else
  echo "publish-pages: committed to local gh-pages (not pushed)"
fi
