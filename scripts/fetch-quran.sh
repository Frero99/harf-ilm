#!/bin/bash
# Downloads the full Quran (114 surahs: words, tajwid marks, transliteration, Saheeh International)
# from the quran.com API into data/quran/NNN.js. Resumes; skips surahs already saved.
cd "$(dirname "$0")/.." || exit 1
mkdir -p data/quran
API="https://api.quran.com/api/v4/verses/by_chapter"
Q="language=en&words=true&word_fields=text_uthmani,text_uthmani_tajweed&translations=20&fields=text_uthmani&per_page=50"
ok=0; fail=0
for c in $(seq 1 114); do
  out="data/quran/$(printf %03d "$c").js"
  if [ -s "$out" ]; then ok=$((ok+1)); continue; fi
  tmp="$out.part"; printf 'QURAN_LOAD(%d,[' "$c" > "$tmp"; p=1; first=1; good=1
  while [ -n "$p" ]; do
    json=$(curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 20 "$API/$c?$Q&page=$p") || { good=0; break; }
    [ $first -eq 1 ] || printf ',' >> "$tmp"; first=0
    printf '%s' "$json" >> "$tmp"
    p=$(printf '%s' "$json" | grep -o '"next_page":[0-9]*' | head -1 | cut -d: -f2)
  done
  if [ $good -eq 1 ]; then printf ']);\n' >> "$tmp"; mv "$tmp" "$out"; ok=$((ok+1)); else rm -f "$tmp"; fail=$((fail+1)); fi
  printf "\r  Quran text: surah %3d of 114" "$c"
done
echo ""; echo "  Quran text: $ok saved, $fail failed."
[ "$fail" -eq 0 ]
