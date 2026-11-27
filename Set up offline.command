#!/bin/bash
# Harfora on your Mac: one-time offline setup. Run once while online (re-run to resume).
# Downloads the full Quran text, the fonts, and recitations, and creates Harfora.app.
# Non-interactive use:  HARFORA_FULL="haramain"  (complete Quran for all 7 Haramain imams)
#                       HARFORA_FULL="2 5"       (complete Quran for reciters 2 and 5)
cd "$(dirname "$0")" || exit 1
echo ""; echo "  Harfora — offline setup"; echo "  ------------------------"
mkdir -p fonts audio data/quran
ok=0; fail=0
dl(){ if [ -s "$2" ]; then ok=$((ok+1)); return; fi
  if curl -fsSL --retry 2 --connect-timeout 15 -o "$2.part" "$1"; then mv "$2.part" "$2"; ok=$((ok+1)); else rm -f "$2.part"; fail=$((fail+1)); fi; }

echo "  1/4  Fonts..."
G="https://github.com/google/fonts/raw/main/ofl"
dl "$G/amiri/Amiri-Regular.ttf" fonts/Amiri-Regular.ttf
dl "$G/amiri/Amiri-Bold.ttf" fonts/Amiri-Bold.ttf
dl "$G/notonaskharabic/NotoNaskhArabic%5Bwght%5D.ttf" fonts/NotoNaskhArabic.ttf
dl "$G/nunito/Nunito%5Bwght%5D.ttf" fonts/Nunito.ttf
dl "$G/cinzel/Cinzel%5Bwght%5D.ttf" fonts/Cinzel.ttf

echo "  2/4  The full Quran text (114 surahs)..."
bash scripts/fetch-quran.sh || bash scripts/fetch-quran.sh

echo "  3/4  Recitations"
RECITERS=(Abdurrahmaan_As-Sudais_192kbps MaherAlMuaiqly128kbps Yasser_Ad-Dussary_128kbps Abdullaah_3awwaad_Al-Juhaynee_128kbps Saood_ash-Shuraym_128kbps Salah_Al_Budair_128kbps Hudhaify_128kbps Alafasy_128kbps Nasser_Alqatami_128kbps Ghamadi_40kbps)
NAMES=("Abdur-Rahman As-Sudais" "Maher Al-Muaiqly" "Yasser Ad-Dossari" "Abdullah Al-Juhany" "Saud Ash-Shuraim" "Salah Al-Budair" "Ali Al-Hudhaify" "Mishary Alafasy" "Nasser Al-Qatami" "Saad Al-Ghamdi")
AYAT=(7 286 200 176 120 165 206 75 129 109 123 111 43 52 99 128 111 110 98 135 112 78 118 64 77 227 93 88 69 60 34 30 73 54 45 83 182 88 75 85 54 53 89 59 37 35 38 29 18 45 60 49 62 55 78 96 29 22 24 13 14 11 11 18 12 12 30 52 52 44 28 28 20 56 40 31 50 40 46 42 29 19 36 25 22 17 19 26 30 20 15 21 11 8 8 19 5 8 8 11 11 8 3 9 5 4 7 3 6 3 5 4 5 6)
PICKS="$HARFORA_FULL"
if [ -z "$PICKS" ]; then
  echo "       Which reciters do you want for the COMPLETE Quran offline? (each roughly 0.5–1.3 GB)"
  for i in "${!NAMES[@]}"; do echo "         $((i+1))) ${NAMES[$i]}"; done
  echo "         h) All 7 Haramain imams (1–7)    0) None (short surahs only)"
  read -r -p "       Your choice, e.g. 2 or 1 3 5 or h [2]: " PICKS; PICKS=${PICKS:-2}
fi
[ "$PICKS" = "h" ] || [ "$PICKS" = "haramain" ] && PICKS="1 2 3 4 5 6 7"
SHORT="1 103 105 106 108 109 110 111 112 113 114"
echo "       Short surahs for all 10 reciters..."
for r in "${RECITERS[@]}"; do mkdir -p "audio/$r"
  for s in $SHORT; do n=${AYAT[$((s-1))]}; for ((a=1;a<=n;a++)); do f=$(printf "%03d%03d.mp3" "$s" "$a"); dl "https://everyayah.com/data/$r/$f" "audio/$r/$f"; done; done; done
dl "https://everyayah.com/data/${RECITERS[0]}/001001.mp3" "audio/${RECITERS[0]}/001001.mp3"
for k in $PICKS; do
  if [[ "$k" =~ ^[0-9]+$ ]] && [ "$k" -ge 1 ] && [ "$k" -le 10 ]; then
    r=${RECITERS[$((k-1))]}; echo "       Complete Quran: ${NAMES[$((k-1))]}"
    for s in $(seq 1 114); do n=${AYAT[$((s-1))]}
      for ((a=1;a<=n;a++)); do f=$(printf "%03d%03d.mp3" "$s" "$a"); dl "https://everyayah.com/data/$r/$f" "audio/$r/$f" & 
        while [ "$(jobs -r | wc -l)" -ge 6 ]; do sleep 0.05; done; done
      wait; printf "\r         surah %3d of 114" "$s"; done; echo "  ✓"
  fi
done

echo "  4/4  Creating the Harfora app..."
HERE="$(pwd)"
osacompile -o "$HERE/Harfora.app" -e "set p to \"$HERE/index.html\"
try
  do shell script \"open -na 'Google Chrome' --args --app=file://\" & quoted form of p
on error
  do shell script \"open \" & quoted form of p
end try" >/dev/null 2>&1 && echo "       Harfora.app created."
TOTAL=$(find audio -name '*.mp3' | wc -l | tr -d ' ')
echo ""; echo "  Done. Quran text: $(ls data/quran/*.js 2>/dev/null | wc -l | tr -d ' ')/114 surahs · recitation files: $TOTAL"
echo "  Open Harfora.app (or index.html) to start."
[ -z "$HARFORA_FULL" ] && open "$HERE/index.html"
exit 0
