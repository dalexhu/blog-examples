"""Reads a finished PDF and checks it against the layout rules. Arguments: PDF, data file."""
import csv, re, sys
from collections import Counter
import pdfplumber

MIN_SIZE, MARGIN, CONTRAST = 8, 54, 4.5
NUMBERS = {'weight': (186, 274), 'purity': (274, 352)}  # left and right edge of the column
REMARK, FOOTER = 400, MARGIN + 20
bad = []


def rule(name, problem):
    if problem:
        bad.append(name)
    print(f"  {'FAIL' if problem else 'ok  '}  {name:<34}{problem or ''}".rstrip())


def contrast(color):
    if color is None or len(color) not in (1, 3):
        return 21
    rgb = color * 3 if len(color) == 1 else color
    lin = [c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb]
    return 1.05 / (0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2] + 0.05)


pdf = pdfplumber.open(sys.argv[1])
rows = list(csv.DictReader(open(sys.argv[2])))
pages = [(p, p.extract_words(), p.extract_text()) for p in pdf.pages]
chars = [c for p in pdf.pages for c in p.chars if c['text'].strip()]
flat = ' '.join(' '.join(w['text'] for w in words) for _, words, _ in pages)

def sample_id(word):
    return MARGIN <= word['x0'] < MARGIN + 60 and re.fullmatch(r'S-\d+', word['text'])


expected = Counter(row['sample'] for row in rows)
seen = Counter(w['text'] for _, words, _ in pages for w in words if sample_id(w))
rule('sample IDs and counts', '; '.join(f'{label} {n} x {key}'
     for label, counts in [('missing', expected - seen), ('extra', seen - expected)]
     for key, n in counts.items()))

# A remark may wrap, so take all words between the lines above and below the sample's name.
cut = []
for row in rows:
    for page, words, _ in pages:
        for name in (w for w in words if sample_id(w) and w['text'] == row['sample']):
            middle = (name['top'] + name['bottom']) / 2
            lines = [e['top'] for e in page.horizontal_edges if e['x1'] > REMARK + 50]
            above, below = max(y for y in lines if y < middle), min(y for y in lines if y > middle)
            near = [w['text'] for w in words if above - 1 < w['top'] < below and w['x0'] > REMARK]
            wanted = Counter(row['remark'].split())
            missing = (wanted - Counter(near)).total()
            if missing:
                cut.append(f"{row['sample']} lost {missing} of {wanted.total()} words")
rule('all text is there', '; '.join(cut))
rule('no "null"', f"{flat.split().count('null')} times" if 'null' in flat.split() else '')

labels = ['Sample', 'Weight', 'Remark']
rule('column titles on every page', ', '.join(f'missing on page {i}' for i, (_, _, t) in enumerate(pages, 1) if not all(l in t for l in labels)))
total = len(pages)
found = [re.search(r'Page (\d+) of (\d+)', t) for _, _, t in pages]
rule('page numbers', '; '.join(m.group(0) if m else 'none' for i, m in enumerate(found, 1) if not m or m.groups() != (str(i), str(total))))

spread = []
for name, (left, right) in NUMBERS.items():
    points = set()
    for page in pdf.pages:
        # Read the column alone: without padding, "95.01" and "Pass" come out as one word.
        column = page.filter(lambda o: o['object_type'] == 'char' and left < (o['x0'] + o['x1']) / 2 < right
                             and o['bottom'] < page.height - FOOTER)
        for w in column.extract_words():
            if re.fullmatch(r'\d+(\.\d+)?', w['text']):
                dots = [c['x0'] for c in column.chars if c['text'] == '.' and abs(c['top'] - w['top']) < 2]
                points.add(round(dots[0] if dots else w['x1']))
    if not points:
        spread.append(f"{name}: no values")
    elif max(points) - min(points) > 1:
        spread.append(f'{name}: {max(points) - min(points)} pt apart')
glued = [w['text'] for _, words, _ in pages for w in words if re.fullmatch(r'[\d.]+(Pass|Fail)', w['text'])]
rule('columns do not touch', glued[0] if glued else '')
rule('decimal points line up', '; '.join(spread))

# Every horizontal line of the table should run from margin to margin.
short = 0
for page in pdf.pages:
    lines = {}
    for e in page.horizontal_edges:
        lines.setdefault(round(e['top']), set()).update(range(round(e['x0']), round(e['x1'])))
    short += sum(len(x) < page.width - 2 * MARGIN - 8 for x in lines.values())
rule('table lines are complete', f'{short} stop halfway' if short else '')

small = min(c['size'] for c in chars)
rule(f'no text below {MIN_SIZE} pt', f'{small:.1f} pt' if small < MIN_SIZE - 0.05 else '')
low = min(contrast(c['non_stroking_color']) for c in chars)
rule(f'contrast at least {CONTRAST}', f'{low:.2f}' if low < CONTRAST else '')
out = [w['text'] for p, words, _ in pages for w in words if w['x0'] < MARGIN - 1 or w['x1'] > p.width - MARGIN + 1]
rule('text stays inside the margins', ' '.join(out[:3]))
rule('fonts are embedded', ', '.join(sorted({c['fontname'] for c in chars if '+' not in c['fontname']})))
rule('dates are YYYY-MM-DD', ', '.join(re.findall(r'\d\d/\d\d/\d{4}', flat)[:1]))
made = re.search(r'Generated: (\S+( \d\S+)?)', flat).group(1)
rule('the time has a time zone', '' if re.search(r'(Z|[+-]\d\d:\d\d)$', made) else re.sub(r'\d', '0', made))
print(f'  {total} pages, {len(bad)} problems')
sys.exit(bool(bad))
