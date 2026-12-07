#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
repo=$PWD
render_dir=$(mktemp -d)
trap 'rm -rf -- "$render_dir"' EXIT
cp submission/report.tex "$render_dir/"
for report in incident-response log-analysis; do
  awk -v out="$render_dir" '
    /^## 3[.]/ { second = 1 }
    { print > (out (second ? "/report-second.md" : "/report-first.md")) }
  ' "docs/$report.md"
  (
    cd "$render_dir"
    TEXMFVAR="$render_dir/texmf" lualatex -interaction=nonstopmode -halt-on-error \
      -jobname="$report" report.tex > output.log || { cat output.log; exit 1; }
  )
  cp "$render_dir/$report.pdf" "$repo/submission/"
done
