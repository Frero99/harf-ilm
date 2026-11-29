#!/bin/bash
# Harf Ilm on your Mac: one-time offline setup. Run once while online (re-run to resume).
# Downloads the full Quran text, the fonts, and recitations, and creates "Harf Ilm.app".
# Non-interactive use:  HARFORA_FULL="haramain"  (complete Quran for all 10 Haramain imams)
#                       HARFORA_FULL="2 5"       (complete Quran for reciters 2 and 5)
cd "$(dirname "$0")" || exit 1
echo ""; echo "  Harf Ilm — offline setup"; echo "  ------------------------"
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
RECITERS=(Abdurrahmaan_As-Sudais_192kbps MaherAlMuaiqly128kbps Yasser_Ad-Dussary_128kbps Abdullaah_3awwaad_Al-Juhaynee_128kbps Saood_ash-Shuraym_128kbps Salah_Al_Budair_128kbps Hudhaify_128kbps Muhammad_Ayyoub_128kbps Alafasy_128kbps Nasser_Alqatami_128kbps Ghamadi_40kbps Abdul_Basit_Murattal_192kbps Abdul_Basit_Mujawwad_128kbps Husary_128kbps Husary_128kbps_Mujawwad Husary_Muallim_128kbps Minshawy_Mujawwad_192kbps Hani_Rifai_192kbps Abu_Bakr_Ash-Shaatree_128kbps khalefa_al_tunaiji_64kbps Mohammad_al_Tablaway_128kbps)
NAMES=("Abdur-Rahman As-Sudais" "Maher Al-Muaiqly" "Yasser Ad-Dossari" "Abdullah Al-Juhany" "Saud Ash-Shuraim" "Salah Al-Budair" "Ali Al-Hudhaify" "Muhammad Ayyub" "Mishary Alafasy" "Nasser Al-Qatami" "Saad Al-Ghamdi" "Abdul Basit (Murattal)" "Abdul Basit (Mujawwad)" "Al-Husary (Murattal)" "Al-Husary (Mujawwad)" "Al-Husary (Muallim)" "Al-Minshawi (Mujawwad)" "Hani Ar-Rifai" "Abu Bakr Ash-Shatri" "Khalifa Al-Tunaiji" "Muhammad At-Tablawi")
AYAT=(7 286 200 176 120 165 206 75 129 109 123 111 43 52 99 128 111 110 98 135 112 78 118 64 77 227 93 88 69 60 34 30 73 54 45 83 182 88 75 85 54 53 89 59 37 35 38 29 18 45 60 49 62 55 78 96 29 22 24 13 14 11 11 18 12 12 30 52 52 44 28 28 20 56 40 31 50 40 46 42 29 19 36 25 22 17 19 26 30 20 15 21 11 8 8 19 5 8 8 11 11 8 3 9 5 4 7 3 6 3 5 4 5 6)
PICKS="$HARFORA_FULL"
if [ -z "$PICKS" ]; then
  echo "       Which reciters do you want for the COMPLETE Quran offline? (each roughly 0.5–1.3 GB)"
  for i in "${!NAMES[@]}"; do echo "         $((i+1))) ${NAMES[$i]}"; done
  echo "         h) All Haramain imams (1–8, plus Bandar Baleelah and Ahmed Talib Hameed)    0) None (short surahs only)"
  read -r -p "       Your choice, e.g. 2 or 1 3 5 or h [2]: " PICKS; PICKS=${PICKS:-2}
fi
WHOLE=""
[ "$PICKS" = "h" ] || [ "$PICKS" = "haramain" ] && { PICKS="1 2 3 4 5 6 7 8"; WHOLE="bandar ahmad"; }
SHORT="1 103 105 106 108 109 110 111 112 113 114"
echo "       Short surahs for all ${#RECITERS[@]} reciters..."
for r in "${RECITERS[@]}"; do mkdir -p "audio/$r"
  for s in $SHORT; do n=${AYAT[$((s-1))]}; for ((a=1;a<=n;a++)); do f=$(printf "%03d%03d.mp3" "$s" "$a"); dl "https://everyayah.com/data/$r/$f" "audio/$r/$f"; done; done; done
dl "https://everyayah.com/data/${RECITERS[0]}/001001.mp3" "audio/${RECITERS[0]}/001001.mp3"
for k in $PICKS; do
  if [[ "$k" =~ ^[0-9]+$ ]] && [ "$k" -ge 1 ] && [ "$k" -le ${#RECITERS[@]} ]; then
    r=${RECITERS[$((k-1))]}; echo "       Complete Quran: ${NAMES[$((k-1))]}"
    for s in $(seq 1 114); do n=${AYAT[$((s-1))]}
      for ((a=1;a<=n;a++)); do f=$(printf "%03d%03d.mp3" "$s" "$a"); dl "https://everyayah.com/data/$r/$f" "audio/$r/$f" & 
        while [ "$(jobs -r | wc -l)" -ge 6 ]; do sleep 0.05; done; done
      wait; printf "\r         surah %3d of 114" "$s"; done; echo "  ✓"
  fi
done

# Reciters with one file per surah (mp3quran.net, Quran Central) plus their āyah timings
tim(){ # $1 read id, $2 surah, $3 folder
  t="audio/$3/$(printf %03d "$2").t.js"; [ -s "$t" ] && return
  curl -fsSL -A "Mozilla/5.0" "https://www.mp3quran.net/api/v3/ayat_timing?surah=$2&read=$1" -o "$t.json" 2>/dev/null && command -v python3 >/dev/null &&
  python3 -c "import json,sys;d=json.load(open(sys.argv[1]));print('TIMING_LOAD(%s,%s,%s);'%(sys.argv[2],sys.argv[3],json.dumps([[a['ayah'],a['start_time']/1000,a['end_time']/1000] for a in d])))" "$t.json" "$1" "$2" > "$t" 2>/dev/null || rm -f "$t"
  rm -f "$t.json"; }
whole(){ # $1 folder, $2 base url, $3 read id, $4 missing surahs, $5 name
  mkdir -p "audio/$1"; echo "       Whole surahs: $5"
  for s in $(seq 1 114); do case " $4 " in *" $s "*) continue;; esac
    f=$(printf %03d "$s"); dl "$2$f.mp3" "audio/$1/$f.mp3"; tim "$3" "$s" "$1"; printf "\r         surah %3d of 114" "$s"; done; echo "  ✓"; }
if [ -z "$HARFORA_FULL" ] && [ -z "$WHOLE" ]; then
  read -r -p "       Also download Bandar Baleelah and Ahmed Talib Hameed (whole surahs, about 1.5 GB)? [y/N]: " yn
  [ "$yn" = "y" ] || [ "$yn" = "Y" ] && WHOLE="bandar ahmad"; fi
case " $WHOLE " in *" bandar "*) whole bandar-baleela "https://cdn.mp3quran.net/audio/bandar-baleela/r1/" 217 "" "Bandar Baleelah";; esac
case " $WHOLE " in *" ahmad "*) whole ahmad-humaid "https://cdn.mp3quran.net/audio/ahmad-humaid/r1/" 137 "9 14 16 17 23 24 33" "Ahmed Talib Hameed";; esac
echo "       Abdul Muttalib Ibn Achoura (39 surahs, Asbahani)..."; mkdir -p audio/ibn-achoura
for p in 1:001 6:006 12:010 13:013 14:014 15:015 16:016 17:017 18:018 23:023 25:025 35:035 36:036 37:037 44:044 45:045 46:046 47:047 48:048 49:049 50:050 52:052 53:053 54:054 55:055 56:056 57:057 58:058 59:059 79:079 80:080 82:082 87:087 91:091 92:092 93:093 94:094 95:095 96:096; do
  s=${p%%:*}; src=${p##*:}; out="audio/ibn-achoura/$(printf %03d "$s").mp3"; [ -s "$out" ] && continue
  curl -fsSL -A "Mozilla/5.0 (Macintosh)" --retry 2 -o "$out.part" "https://podcasts.qurancentral.com/abdul-muttalib-ibn-achoura-asbahani/abdul-muttalib-ibn-achoura-$src.mp3" && mv "$out.part" "$out" || rm -f "$out.part"; done

echo "       Duas, ruqyah and more reciters..."
command -v python3 >/dev/null && python3 scripts/fetch-extras.py || echo "       (python3 not found: skipped duas, ruqyah and the extra reciters)"

echo "  4/4  Creating the Harf Ilm app..."
HERE="$(pwd)"
osacompile -o "$HERE/Harf Ilm.app" -e "set p to \"$HERE/index.html\"
try
  do shell script \"open -na 'Google Chrome' --args --app=file://\" & quoted form of p
on error
  do shell script \"open \" & quoted form of p
end try" >/dev/null 2>&1 && echo "       Harf Ilm.app created."
TOTAL=$(find audio -name '*.mp3' | wc -l | tr -d ' ')
echo ""; echo "  Done. Quran text: $(ls data/quran/*.js 2>/dev/null | wc -l | tr -d ' ')/114 surahs · recitation files: $TOTAL"
echo "  Open Harf Ilm.app (or index.html) to start."
[ -z "$HARFORA_FULL" ] && open "$HERE/index.html"
exit 0
