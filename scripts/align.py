"""Find where each āyah starts in a whole-surah recording, using the on-device Quran model (HisnLabs tajweed-v2):
the model writes what it hears in the Quran phonetic script, which is aligned with the expected script of the surah
(data/tajweed). Output: data/timings/<reciter>.js  ->  TIMING_SET('<reciter>', {surah: [[ayah, start, end], ...]})
Usage: python align.py <reciter-folder> [surah ...]      (run from the Harf Ilm folder)"""
import sys, os, json, re, time
import numpy as np, onnxruntime as ort, Levenshtein
import av
from faster_whisper.feature_extractor import FeatureExtractor

PH = ["ء","ب","ت","ث","ج","ح","خ","د","ذ","ر","ز","س","ش","ص","ض","ط","ظ","ع","غ","ف","ق","ك","ل","م","ن","ه","و","ي","ا","ۦ","ۥ","َ","ُ","ِ","۪","ـ","ٲ","ڇ","ں","۾","ۜ","ؙ"]
SESS = ort.InferenceSession('models/tajweed-v2-int8.onnx', providers=['CPUExecutionProvider'])
FE = FeatureExtractor(feature_size=80)
LEAD = 6400

def decode_audio(path, sampling_rate=16000):
    out = []
    with av.open(path) as c:
        rs = av.AudioResampler(format='flt', layout='mono', rate=sampling_rate)
        for fr in c.decode(audio=0):
            for r in rs.resample(fr): out.append(r.to_ndarray().reshape(-1))
        for r in rs.resample(None): out.append(r.to_ndarray().reshape(-1))
    return np.concatenate(out).astype(np.float32)

def hear1(x, off):
    a = np.concatenate([np.zeros(LEAD, np.float32), x, np.zeros(LEAD, np.float32)])
    mel = FE(a, padding=0); mel = mel[:, :min(3000, mel.shape[1] // 2 * 2)]
    lp = SESS.run(None, {'mel': mel[None].astype(np.float32), 'riwaya': np.array([0], np.int64)})[0][0]
    ids = lp.argmax(-1); step = len(a) / 16000 / lp.shape[0]
    out, prev = [], 0
    for t, i in enumerate(ids):
        if i != prev and i != 0: out.append((PH[i - 1], (t + 0.5) * step - LEAD / 16000 + off))
        prev = i
    return out

def hear(x):
    MAX = 28 * 16000; o = 0; out = []
    while o < len(x):
        e = min(len(x), o + MAX)
        if len(x) - o > MAX + 16000:  # cut at the quietest 0.2 s between 18 and 28 s
            seg = x[o + 18 * 16000:o + MAX]
            en = np.convolve(seg * seg, np.ones(3200), 'valid')[::800]
            e = o + 18 * 16000 + int(np.argmin(en)) * 800 + 1600
        out += hear1(x[o:e], o / 16000); o = e
    return out

def refs(n):
    s = open(f'data/tajweed/{n:03d}.js', encoding='utf-8').read()
    return [it[0] if it else '' for it in json.loads(s[s.index(',') + 1:s.rindex(')')])]

BASMALA = refs(1)[0]
ISTI = 'ءَعُۥۥذُبِللَااهِمِنَششَيطَاانِررَجِۦۦۦۦم'

def align(n, x):
    H = hear(x)
    ay = refs(n)
    # what may come before āyah 1: the isti'ādha and/or the basmala; keep the opening that fits the first 20 s best
    opts = [BASMALA, ISTI + BASMALA] if n not in (1, 9) else ['', ISTI]
    head = ''.join(h[0] for h in H[:min(len(H), 250)])
    pre = min(opts, key=lambda o: Levenshtein.distance(head, (o + ''.join(ay))[:len(head)]))
    R = pre + ''.join(ay)
    bounds = [len(pre)]
    for a in ay: bounds.append(bounds[-1] + len(a))
    hs, p, mapped = 0, 0, [None] * len(H)
    while hs < len(H):
        Hw = ''.join(h[0] for h in H[hs:hs + 400])
        if p >= len(R): break
        # the stretch of the expected script this window covers: the length that matches best (free end)
        lo, hi = max(1, int(len(Hw) * 0.7)), int(len(Hw) * 1.35) + 40
        best = min(range(lo, hi, 4), key=lambda L: Levenshtein.distance(Hw, R[p:p + L]) - 0.001 * L)
        best = min(range(max(1, best - 4), best + 5), key=lambda L: Levenshtein.distance(Hw, R[p:p + L]) - 0.001 * L)
        Rw = R[p:p + best]
        last = None
        for tag, i1, i2, j1, j2 in Levenshtein.opcodes(Hw, Rw):
            if tag in ('equal', 'replace'):
                for k in range(i2 - i1):
                    mapped[hs + i1 + k] = p + j1 + min(k, j2 - j1 - 1)
                if tag == 'equal': last = (i2 - 1, j2 - 1)
        if last is None:
            hs += max(1, len(Hw)); continue
        adv = last[0] + 1
        if adv < 200: adv = len(Hw)
        mi = mapped[hs + adv - 1]
        p = mi + 1 if mi is not None else p + last[1] + 1
        hs += adv
    # per āyah: first and last heard symbol that maps into it
    first, lastt = [None] * len(ay), [None] * len(ay)
    for k, m in enumerate(mapped):
        if m is None or m < bounds[0]: continue
        a = next((i for i in range(len(ay)) if bounds[i] <= m < bounds[i + 1]), None)
        if a is None: continue
        t = H[k][1]
        if first[a] is None or t < first[a]: first[a] = t
        if lastt[a] is None or t > lastt[a]: lastt[a] = t
    # keep starts increasing; fill gaps by length
    st = first[:]
    for i in range(len(st)):
        if st[i] is not None and i and any(v is not None and v >= st[i] for v in st[:i]): st[i] = None
    dur = len(x) / 16000
    known = [i for i, v in enumerate(st) if v is not None]
    if not known: return None, 0
    for i in range(len(st)):
        if st[i] is None:
            a = max([k for k in known if k < i], default=None); b = min([k for k in known if k > i], default=None)
            if a is not None and b is not None:
                w = [len(ay[j]) for j in range(a, b)]; st[i] = st[a] + (st[b] - st[a]) * sum(w[:i - a]) / sum(w)
            elif a is not None: st[i] = st[a] + (dur - st[a]) * (i - a) / (len(st) - a)
            else: st[i] = st[b] * i / max(1, b)
    out = []
    for i in range(len(ay)):
        prev_end = (lastt[i - 1] if i and lastt[i - 1] is not None else (st[i - 1] if i else 0)) + 0.12
        s = (prev_end + st[i] - 0.08) / 2 if i else max(0.0, st[i] - 0.35)
        if i and s <= out[-1][1]: s = out[-1][1] + 0.05
        out.append([i + 1, round(s, 2), 0])
    for i in range(len(out)): out[i][2] = out[i + 1][1] if i + 1 < len(out) else round(dur, 2)
    cov = sum(1 for v in first if v is not None) / len(ay)
    return out, cov

if __name__ == '__main__':
    rc = sys.argv[1]; folder = f'audio/{rc}'
    only = [int(a) for a in sys.argv[2:]]
    path = f'data/timings/{rc}.js'; os.makedirs('data/timings', exist_ok=True)
    have = {}
    if os.path.exists(path):
        s = open(path, encoding='utf-8').read(); have = json.loads(s[s.index('{'):s.rindex('}') + 1])
    files = sorted(f for f in os.listdir(folder) if re.fullmatch(r'\d{3}\.mp3', f))
    for f in files:
        n = int(f[:3])
        if only and n not in only: continue
        if not only and str(n) in have: continue
        t0 = time.time(); x = decode_audio(f'{folder}/{f}', sampling_rate=16000)
        tm, cov = align(n, x)
        if tm: have[str(n)] = tm
        print(rc, n, f'{len(x)/16000:.0f}s audio', f'{time.time()-t0:.0f}s', f'coverage {cov:.0%}', flush=True)
        open(path, 'w', encoding='utf-8').write("TIMING_SET('%s',%s);" % (rc, json.dumps(have, separators=(',', ':'))))
