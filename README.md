# Harf Ilm — Arabic & Quran

Learn Arabic from the alphabet to the Quran: Duolingo-style lessons, spaced-repetition review,
the full Quran word by word with tajwīd colours and coloured transliteration, the Haramain
imams' recitations, and recitation practice with word-by-word correction.

**Use it online:** https://frero99.github.io/harf-ilm/  
Install it: on iPhone, Share → *Add to Home Screen*; on Mac, the install icon in Chrome's address bar.
Then open **Me → Save for offline** to keep the Quran and the reciters on the device.

**Fully offline on a Mac:** download this repository, then double-click `Set up offline.command`
once while online. It saves the Quran text, fonts and recitations into the folder and creates `Harf Ilm.app`.

Data: Quran text, word meanings, transliteration and tajwīd marks from the quran.com API;
translation: Saheeh International; recitations from everyayah.com.
Speech recognition (Recite tab, speaking exercises) uses the browser's online service.

Tafsīr from the quran.com API. Similar-verse (mutashābihāt) list computed from the Quran text.

**Tajwīd checker (Recite → Tajwīd):** runs on the device with [HisnLabs tajweed-v2](https://huggingface.co/HisnLabs/tajweed-v2)
(Apache-2.0; built on tarteel-ai/whisper-base-ar-quran, Apache-2.0). `models/tajweed-v2-int8.onnx` is that model re-quantized
for the browser (MatMul weights int8, convolutions kept in float). `data/tajweed/` holds the expected phonetic script of
every āyah, made with [quran-transcript](https://github.com/obadx/quran-transcript) (MIT). The rule engine in `index.html`
is a JavaScript port of the model's `imam.py`. Runtime: [ONNX Runtime Web](https://github.com/microsoft/onnxruntime) (MIT), in `vendor/ort/`.
It is a practice aid, not a certification: it can mark some correct words, and a teacher has the final word.
