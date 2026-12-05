# mktestfonts.py LCM DIR: run by tools/mktestfonts, which says what
# it writes and why. fontforge's Python, not a Python of its own.

import fontforge, sys, os, re

lcm, out = sys.argv[1], sys.argv[2]

SANS = '/usr/share/fonts/dejavu-sans-fonts/DejaVuSans.ttf'
SERIF = '/usr/share/fonts/linux-libertine-fonts/LinLibertine_R.otf'

# the LCM file's glyph names
names = []
for line in open(lcm, encoding='latin-1'):
    f = line.split()
    if len(f) >= 3 and not line.startswith('#') and f[2] != '-none-':
        names.append(f[2])

# candidate single pairs for the format 1 lookup: digits and
# punctuation, which class kerning seldom covers
CANDIDATES = [('one', 'seven', -60), ('seven', 'one', -40),
              ('zero', 'one', -30), ('four', 'seven', -50),
              ('two', 'three', -25), ('period', 'one', -35)]

def feature_tags(f, lookup):
    return [ft for ft, sc in f.getLookupInfo(lookup)[2]]

# PoloutTestSerifX's characters beyond LtLatin1.LCM's (PLAN.md, Phase
# 14.5): Latin Extended-A, and the Greek and Cyrillic letters, more
# than one page of 128 holds
EXTRA = list(range(0x100, 0x180)) + list(range(0x386, 0x3cf)) + \
    list(range(0x400, 0x460))

def kept_glyphs(f, extra=()):
    byuni = {}
    for g in f.glyphs():
        if g.unicode >= 0 and g.unicode not in byuni:
            byuni[g.unicode] = g.glyphname
    keep = {'.notdef'}
    for n in names:
        if n in f:
            keep.add(n)
        else:
            u = fontforge.unicodeFromName(n)
            if u in byuni:
                keep.add(byuni[u])
    for u in extra:
        if u in byuni:
            keep.add(byuni[u])
    # the ligatures of liga whose components are all kept, until no
    # more are found
    ligas = [s for l in f.gsub_lookups if 'liga' in feature_tags(f, l)
             for s in f.getLookupSubtables(l)]
    more = True
    while more:
        more = False
        for g in f.glyphs():
            if g.glyphname in keep:
                continue
            for p in g.getPosSub('*'):
                if p[0] in ligas and p[1] == 'Ligature' \
                        and all(c in keep for c in p[2:]):
                    keep.add(g.glyphname); more = True
                    break
    # the components of composites, until no more are found
    more = True
    while more:
        more = False
        for n in list(keep):
            for r in f[n].references:
                if r[0] not in keep:
                    keep.add(r[0]); more = True
    return keep

def subset(path, fontname, family, oldkern_only, extra=()):
    f = fontforge.open(path)
    keep = kept_glyphs(f, extra)
    for l in list(f.gsub_lookups):
        if oldkern_only or 'liga' not in feature_tags(f, l):
            f.removeLookup(l)
    kerns = []
    for l in list(f.gpos_lookups):
        if 'kern' not in feature_tags(f, l):
            f.removeLookup(l)
        else:
            kerns.append(l)
    for g in list(f.glyphs()):
        if g.glyphname not in keep:
            f.removeGlyph(g)
    # the names, as the licences ask: none of the original's
    old = {k: v for lang, k, v in f.sfnt_names if lang == 'English (US)'}
    f.fontname = fontname
    f.familyname = family
    f.fullname = family
    f.version = '1.0'
    f.uniqueid = 0
    f.xuid = ''
    f.copyright = (old.get('Copyright', f.copyright) +
                   ' Subset and renamed for polout\'s tests.')
    sn = [('English (US)', 'Copyright', f.copyright),
          ('English (US)', 'Family', family),
          ('English (US)', 'SubFamily', 'Regular'),
          ('English (US)', 'UniqueID', family + ' 1.0'),
          ('English (US)', 'Fullname', family),
          ('English (US)', 'Version', 'Version 1.0'),
          ('English (US)', 'PostScriptName', fontname)]
    for k in ('License', 'License URL'):
        if k in old:
            sn.append(('English (US)', k, old[k]))
    f.sfnt_names = tuple(sn)
    return f, kerns

def kpx(f):
    tmp = os.path.join(out, '.mktestfonts.afm')
    f.generate(tmp)
    pairs = set()
    for line in open(tmp, encoding='latin-1'):
        m = re.match(r'KPX (\S+) (\S+)', line)
        if m:
            pairs.add((m.group(1), m.group(2)))
    os.remove(tmp)
    return pairs

def add_pairs(f, kerns):
    have = kpx(f)
    sl = (('DFLT', ('dflt',)), ('latn', ('dflt',)))
    f.addLookup('polout pairs', 'gpos_pair', (), (('kern', sl),), kerns[-1])
    f.addLookupSubtable('polout pairs', 'polout pairs 1')
    n = 0
    for a, b, k in CANDIDATES:
        if (a, b) not in have and a in f and b in f and n < 4:
            f[a].addPosSub('polout pairs 1', b, 0, 0, k, 0, 0, 0, 0, 0)
            n += 1

f, kerns = subset(SANS, 'PoloutTestSans', 'Polout Test Sans', False)
add_pairs(f, kerns)
f.generate(os.path.join(out, 'PoloutTestSans.ttf'),
           flags=('opentype', 'old-kern'))
f.close()

f, kerns = subset(SANS, 'PoloutTestSansK', 'Polout Test Sans K', True)
f.generate(os.path.join(out, 'PoloutTestSansK.ttf'),
           flags=('old-kern', 'short-post'))
f.close()

f, kerns = subset(SERIF, 'PoloutTestSerif', 'Polout Test Serif', False)
add_pairs(f, kerns)
f.generate(os.path.join(out, 'PoloutTestSerif.otf'), flags=('opentype',))
f.close()

f, kerns = subset(SERIF, 'PoloutTestSerifX', 'Polout Test Serif X', False,
                  EXTRA)
add_pairs(f, kerns)
f.generate(os.path.join(out, 'PoloutTestSerifX.otf'), flags=('opentype',))
f.close()
