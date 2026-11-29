#!/usr/bin/env python3
"""Harfora offline extras: duas (Hisn al-Muslim text + audio), ruqyah recordings, Ahmad Al-Ajmy,
Badr Al-Turki and Al-Minshawi (whole surahs + āyah timings), and Ibn Achoura's Asbahani surahs from midad.com.
Run from the Harfora folder. Safe to re-run: finished files are skipped."""
import json, os, re, sys, urllib.request, urllib.parse, concurrent.futures as cf
UA = {'User-Agent': 'Mozilla/5.0 (Macintosh)'}
def get(url, binary=True):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=60) as r:
        d = r.read()
    return d if binary else d.decode('utf-8-sig')
def save(url, path):
    if os.path.exists(path) and os.path.getsize(path) > 0: return True
    os.makedirs(os.path.dirname(path), exist_ok=True)
    try:
        d = get(url)
        open(path + '.part', 'wb').write(d); os.replace(path + '.part', path); return True
    except Exception as e:
        print('   could not get', url, e); return False
def pool(jobs, n=6):
    with cf.ThreadPoolExecutor(n) as ex: list(ex.map(lambda j: save(*j), jobs))
def https(u): return re.sub(r'^http://', 'https://', u or '')

def duas():
    print('  Duas (Hisn al-Muslim)...')
    os.makedirs('data/duas/audio', exist_ok=True)
    idx = json.loads(get('https://www.hisnmuslim.com/api/en/husn_en.json', False))
    open('data/duas/index.js', 'w').write('DUA_LOAD("index",%s);' % json.dumps(idx, ensure_ascii=False))
    jobs = []
    for ch in idx['English']:
        cid = ch['ID']; out = 'data/duas/%s.js' % cid
        try:
            if not os.path.exists(out):
                d = json.loads(get('https://www.hisnmuslim.com/api/en/%s.json' % cid, False))
                open(out, 'w').write('DUA_LOAD(%s,%s);' % (cid, json.dumps(d, ensure_ascii=False)))
            d = json.loads(open(out).read()[len('DUA_LOAD(%s,' % cid):-2])
            for it in list(d.values())[0]:
                if it.get('AUDIO'): jobs.append((https(it['AUDIO']), 'data/duas/audio/%s.mp3' % it['ID']))
        except Exception as e: print('   chapter', cid, e)
    pool(jobs)

def ruqyah():
    print('  Ruqyah recordings...')
    sets = [('Maher-Al-Meaqli-Roqia2', 'maher'), ('e3fasi-Rokia', 'e3fasi'), ('dosari-Roqia', 'dosari'), ('alqtami-Roqiaa', 'alqtami'), ('minshawi-Roqia', 'minshawi')]
    jobs = []
    for ident, p in sets:
        for f in ['seher', 'mass', 'hasd', '3htab' if p == 'minshawi' else '3thab']:
            fn = '%s-%s.mp3' % (p, f); jobs.append(('https://archive.org/download/%s/%s' % (ident, fn), 'audio/ruqyah/%s-%s' % (ident, fn)))
    jobs.append(('https://archive.org/download/RuqyahAs-shariahBySheikhMisharyRashidAl-afasy/QuranI-podDownloding.mp3', 'audio/ruqyah/alafasy-full.mp3'))
    pool(jobs, 3)

def whole(folder, base, read, missing=()):
    print('  Whole surahs:', folder)
    jobs = [(base + '%03d.mp3' % n, 'audio/%s/%03d.mp3' % (folder, n)) for n in range(1, 115) if n not in missing]
    pool(jobs, 4)
    if not read: return
    for n in range(1, 115):
        if n in missing: continue
        out = 'audio/%s/%03d.t.js' % (folder, n)
        if os.path.exists(out): continue
        try:
            d = json.loads(get('https://www.mp3quran.net/api/v3/ayat_timing?surah=%d&read=%d' % (n, read), False))
            open(out, 'w').write('TIMING_LOAD(%d,%d,%s);' % (read, n, json.dumps([[a['ayah'], a['start_time'] / 1000, a['end_time'] / 1000] for a in d])))
        except Exception as e: print('   timing', folder, n, e)

def duruqi():
    print('  Muhammad Mahmoud Al-Duruqi (Qalun)...')
    pool([('https://archive.org/download/mohammed-mahmoud-al-darrouqi/%s.mp3' % f, 'audio/duruqi/%s.mp3' % f) for f in ('008', '012')], 2)

def achoura_midad():
    print('  Ibn Achoura (midad.com)...')
    names = {'الفاتحة':1,'الإسراء':17,'الأحزاب':33,'ص':38,'الأحقاف':46,'محمد':47,'الحجرات':49,'المجادلة':58,'الحشر':59,'الممتحنة':60,'الصف':61,'التغابن':64,'الملك':67,'القلم':68,'الحاقة':69,'المعارج':70,'نوح':71,'الأعلى':87,'الغاشية':88,'الفجر':89,'البلد':90,'الشمس':91,'الليل':92,'الضحى':93,'الشرح':94,'التين':95,'العلق':96,'القدر':97,'البينة':98,'الزلزلة':99,'العاديات':100,'القارعة':101,'التكاثر':102,'العصر':103,'الهمزة':104,'الفيل':105,'قريش':106,'الماعون':107,'الكوثر':108,'الكافرون':109,'النصر':110,'المسد':111,'الإخلاص':112,'الفلق':113,'الناس':114}
    try: col = get('https://midad.com/collection/460731', False)
    except Exception as e: print('   midad unavailable', e); return
    ids = sorted(set(re.findall(r'/recitation/(\d+)', col)))
    for rid in ids:
        try:
            pg = get('https://midad.com/recitation/' + rid, False)
            t = re.search(r'<title>\s*سورة\s+([^<|\-]+?)\s*[<|\-]', pg)
            m = re.search(r'https://[^"\s]+?/recitations/49611/460731/(\d{3})\.mp3\?[^"\s]+', pg)
            if not m: continue
            n = int(m.group(1)); out = 'audio/ibn-achoura/%03d.mp3' % n
            if os.path.exists(out): continue
            save(m.group(0).replace('&amp;', '&'), out)
        except Exception as e: print('   midad', rid, e)

ADHANS = ['azan-alafasy/azan-2019-dubai-tv.mp3', 'azan-alafasy/azan-hejaz-2013-other.mp3', 'azan-alafasy/azan-hejaz-2013-al-fajr.mp3',
          'azan-alafasy/azan-bayaty-2014-other.mp3', 'azan-alafasy/azan-bayaty-2014-al-fajr.mp3', 'azan-alafasy/azan-saba-2014-other.mp3',
          'azan-alafasy/azan-saba-2014-al-fajr.mp3', 'adhan.notifications/Majed_al_Hamathani_Adhan.mp3',
          'MakkahFajrAdhan6913SheikhAliMullah/Makkah Fajr Adhan 6-9-13 Sheikh Ali Mullah.mp3',
          'AzanMagribDomeOfRockFri11.4.14/Azan Magrib Dome of Rock Fri 11.4.14.mp3', 'adhan.notifications/Nasser_al_Qatami_Adhan.mp3',
          'adhan.notifications/Ahmed_al_Imadi_Adhan.mp3', 'adhan.notifications/Dua_after_Adhan.mp3']
def adhans():
    print('  Adhan recordings...')
    pool([('https://archive.org/download/' + urllib.parse.quote(a), 'audio/adhan/' + a.replace('/', '-').replace(' ', '_')) for a in ADHANS], 4)

def tafsir():
    # not run by default: Quran Foundation's terms don't allow offline copies built from the API
    print('  Tafsir: Ibn Kathir (English, abridged) and al-Muyassar (Arabic)...')
    for tid in (169, 16):
        for n in range(1, 115):
            out = 'data/tafsir/%d/%03d.js' % (tid, n)
            if os.path.exists(out): continue
            m, page = {}, 1
            try:
                while page:
                    j = json.loads(get('https://api.quran.com/api/v4/tafsirs/%d/by_chapter/%d?per_page=50&page=%d' % (tid, n, page), False))
                    for t in j.get('tafsirs', []): m[int(t['verse_key'].split(':')[1])] = t.get('text') or ''
                    page = (j.get('pagination') or {}).get('next_page')
                os.makedirs(os.path.dirname(out), exist_ok=True)
                open(out, 'w', encoding='utf-8').write('TAFSIR_LOAD(%d,%d,%s);' % (tid, n, json.dumps(m, ensure_ascii=False)))
            except Exception as e: print('   tafsir', tid, n, e)

if __name__ == '__main__':
    os.chdir(os.path.dirname(os.path.abspath(__file__)) + '/..')
    what = sys.argv[1:] or ['duas', 'ruqyah', 'reciters', 'achoura', 'duruqi', 'adhan']
    if 'duas' in what: duas()
    if 'ruqyah' in what: ruqyah()
    if 'reciters' in what:
        whole('ahmad-ajmi', 'https://cdn.mp3quran.net/audio/ahmad-ajmi/r1/', 5)
        whole('minshawi', 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r1/', 112)
        whole('badr-turki', 'https://cdn.mp3quran.net/audio/badr-turki/r1/', 0)
        whole('ahmad-nufais', 'https://cdn.mp3quran.net/audio/ahmad-nufais/r1/', 259)
        whole('mansour-salimi', 'https://cdn.mp3quran.net/audio/mansour-salimi/r1/', 245)
    if 'achoura' in what: achoura_midad()
    if 'duruqi' in what: duruqi()
    if 'adhan' in what: adhans()
    if 'tafsir' in what: tafsir()
    print('  Extras done.')
