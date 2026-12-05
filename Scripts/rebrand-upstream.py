#!/usr/bin/env python3
"""Rebrand an upstream Lume tree to this fork's names and print the new tree id.

Usage: python3 Scripts/rebrand-upstream.py <repo> <upstream-commit>
Then: git commit-tree <tree> -p <previous rebranded commit> -p <upstream-commit> -m "chore: rebrand ..."
and merge that commit. Find the previous one with: git log --all --grep='rebrand upstream' -1

Two passes, in order:
1. Lume -> Streamen, exactly as every rebrand before the Streyma rename did
   (bilipp. -> hardheaded., Lume/lume/LUME -> Streamen/streamen/STREAMEN).
2. Streamen -> Streyma for code names, paths and docs. Stored and wire names
   keep "Streamen": Swift string-literal contents (except interpolations and
   "Streamen Cloud"), the protected tokens below, JSON files, test fixtures,
   asset names inside .xcassets and the Streamen.icon bundle.
Check: rebranding the previous upstream commit and diffing against the
previous rebranded tree should give an empty diff.
"""
import os, re, subprocess, sys, tempfile

repo, src = sys.argv[1], sys.argv[2]
PREFIX = 'Lu' + 'me'  # spelled apart so the rules don't match this file's own text

def git(*a, inp=None, env=None):
    return subprocess.run(['git', '-C', repo, *a], input=inp, capture_output=True, check=True, env=env).stdout

subs = [
    (re.compile(r'bilipp\.'), 'hardheaded.'),
    (re.compile(r'(?<!bilipp/)(?<!_)' + PREFIX), 'Streamen'),
    (re.compile(r'(?<!bilipp/)(?<![A-Za-z])' + PREFIX.lower()), 'streamen'),
    (re.compile(r'(?<!bilipp/)(?<![A-Za-z])' + PREFIX.upper()), 'STREAMEN'),
]

def pass1(s):
    for r, t in subs:
        s = r.sub(t, s)
    return s

ICONS = r'Streamen(?:Onyx|Cobalt|Plum|Forest|Ember|Daylight|Paper|Sky|Sunny|Blush|Mint|Vision)\b'
PROTECT = [
  r'APPICON_NAME = Streamen\b', ICONS, r'Streamen\.(?:icon|brandassets)', r'StreamenCloud(?:SyncMeta|RecordState|UserData)\b',
  r'[Xx]-[Ss]treamen-[\w-]+', r'streamen://', r'streamen-cloud[\w/.-]*', r'(?:com\.)?hardheaded\.[Ss]treamen[\w.-]*',
  r'_streamen-[\w-]+\._tcp', r'[\w.-]*streamen\.app\b[\w/.-]*', r'iCloud\.[\w.-]+', r'dustintinsley/Streamen[\w-]*',
  r'\.\./Streamen(?:Engine|DVR|Cloud)\b', r'/tmp/Streamen\w*', r'StreamenApp/', r'Streamen-upstream', r'StreamenAndroid',
  r'streamen-dvr', r'\bstreamen\.(?:parental|cloud|sort|liveTV|liveSection)[\w.]*',
]
PROT_RE = re.compile('|'.join('(?:%s)' % p for p in PROTECT))

def rn(s):
    return s.replace('Streamen','Streyma').replace('streamen','streyma').replace('STREAMEN','STREYMA')

def rename_text(s):
    out=[]; i=0
    for m in PROT_RE.finditer(s):
        out.append(rn(s[i:m.start()])); out.append(m.group(0)); i=m.end()
    out.append(rn(s[i:])); return ''.join(out)

def visible_in_literal(s):
    return re.sub(r'Streamen(?=[ -]?Cloud)', 'Streyma', s)

# Swift: keep string-literal contents (except interpolations and "Streamen Cloud")
def swift(src):
    out=[]; i=0; n=len(src)
    while i<n:
        c=src[i]
        if src.startswith('//',i):
            j=src.find('\n',i); j=n if j<0 else j; out.append(rename_text(src[i:j])); i=j; continue
        if src.startswith('/*',i):
            j=src.find('*/',i); j=n if j<0 else j+2; out.append(rename_text(src[i:j])); i=j; continue
        if c=='"' or (c=='#' and re.match(r'#+"',src[i:])):
            j,lit=lit_end(src,i); out.append(lit); i=j; continue
        j=i
        while j<n and src[j] not in '"/#': j+=1
        if j==i: j=i+1
        out.append(rename_text(src[i:j])); i=j
    return ''.join(out)

def lit_end(src,i):
    hashes=0
    while src[i]=='#': hashes+=1; i0=i; i+=1
    start=i-hashes
    multi=src.startswith('"""',i)
    q='"""' if multi else '"'
    i+=len(q); close=q+'#'*hashes
    buf=[src[start:i]]
    while i<len(src):
        if src.startswith('\\'+'#'*hashes+'(',i):
            k=i+len('\\'+'#'*hashes+'('); depth=1; j=k
            while j<len(src) and depth:
                if src[j]=='(' : depth+=1
                elif src[j]==')': depth-=1
                elif src[j]=='"':
                    j2,_=lit_end(src,j); j=j2; continue
                j+=1
            buf.append(src[i:k]); buf.append(swift(src[k:j-1])); buf.append(')'); i=j; continue
        if hashes==0 and src[i]=='\\': buf.append(src[i:i+2]); i+=2; continue
        if src.startswith(close,i):
            buf.append(close); i+=len(close); break
        if not multi and src[i]=='\n': break
        buf.append(src[i]); i+=1
    lit=''.join(buf)
    return i, visible_in_literal(lit)


SKIP_CONTENT = re.compile(r'(\.(?:json|svg|pdf)$|Fixtures/|Scripts/rebrand-upstream\.py$)')
PATH_LITERAL = re.compile(r'"Streamen((?:Tests|UITests)?)(?=[/"])')

def pass2_text(path, s):
    if SKIP_CONTENT.search(path) or not re.search('streamen', s, re.I):
        return s
    name = path.rsplit('/', 1)[-1]
    if name == 'Package.swift':
        return rn(s)
    if path.endswith('.swift'):
        s = swift(s)
        return '\n'.join(l if re.search(r'AppIconSettings|MediaBrowser|"Streamen"\)?\s*$', l) else PATH_LITERAL.sub(r'"Streyma\1', l)
                         for l in s.split('\n'))
    if path.endswith('.xcstrings'):
        return re.sub(r'Streamen(?=[ -]?Cloud)', 'Streyma', s)
    return rename_text(s)

def pass2_path(p):
    parts = p.split('/'); res = []; keep = False
    for part in parts:
        if keep or part == 'Streamen.icon':
            res.append(part); keep = True; continue
        res.append(rn(part))
        if part.endswith('.xcassets'):
            keep = True
    return '/'.join(res)

entries = []
for line in git('ls-tree', '-r', '-z', src).split(b'\0'):
    if not line:
        continue
    meta, path = line.split(b'\t', 1)
    mode, typ, sha = meta.decode().split()
    p1 = pass1(path.decode())
    if typ == 'blob' and mode != '120000':
        data = git('cat-file', 'blob', sha)
        try:
            text = data.decode('utf-8')
        except UnicodeDecodeError:
            text = None
        if text is not None:
            new = pass2_text(p1, pass1(text))
            if new != text:
                sha = git('hash-object', '-w', '--stdin', inp=new.encode()).decode().strip()
    entries.append(f'{mode} {sha}\t{pass2_path(p1)}')

with tempfile.TemporaryDirectory() as d:
    env = dict(os.environ, GIT_INDEX_FILE=os.path.join(d, 'index'))
    git('update-index', '--add', '-z', '--index-info', inp=('\0'.join(entries) + '\0').encode(), env=env)
    print(git('write-tree', env=env).decode().strip())
