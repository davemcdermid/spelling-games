"""Generate the shared Mac and iPad word catalogue at build time."""
import csv
import re
import sys
import unicodedata
from pathlib import Path


def literal(value):
    return '"' + value.replace('\\', '\\\\').replace('"', '\\"') + '"'


def read_list(path):
    entries = []
    seen = set()
    with path.open(encoding='utf-8-sig', newline='') as source:
        rows = csv.reader(source, strict=True)
        try:
            header = [s.strip().lower() for s in next(rows, [])]
            if header not in (['word','grade'], ['word','grade','phrase'],
                              ['word','grade','phrase','meaning']):
                raise ValueError('Expected word,grade with optional phrase and then meaning columns')
            spanish = len(header) == 4
            for row in rows:
                if not any(s.strip() for s in row):
                    continue
                if len(row) != len(header):
                    raise ValueError('Wrong column count. Quote fields containing commas.')
                word, grade, phrase, meaning = [unicodedata.normalize('NFC', s.strip())
                                                for s in row] + [''] * (4-len(row))
                word, grade = word.lower(), grade.lower()
                alphabet = 'a-záéíóúñü' if spanish else 'a-z'
                if not re.fullmatch('[' + alphabet + ']{2,14}', word):
                    raise ValueError('Expected 2–14 supported letters in word')
                if word in seen:
                    raise ValueError('Duplicate spelling ' + word)
                seen.add(word)
                if grade not in ('easy','medium','hard'):
                    raise ValueError('Grade must be easy, medium or hard')
                if spanish and not meaning:
                    raise ValueError('Missing English meaning')
                if not (phrase + meaning).isprintable():
                    raise ValueError('Keep phrases and meanings on one line')
                if phrase:
                    if word not in re.findall(r'[^\W\d_]+', phrase.lower()):
                        raise ValueError('Phrase must contain ' + word)
                    if phrase[-1] not in '.!?':
                        phrase += '.'
                entries.append(f'        Spelling(text: {literal(word)}, grade: .{grade}, '
                               f'phrase: {literal(phrase)}, meaning: {literal(meaning)}),')
            if not entries:
                raise ValueError('No words found')
        except (csv.Error, ValueError) as error:
            raise SystemExit(f'{path}:{rows.line_num}: {error}')
    return '\n'.join(entries)


def generate(folder, override=None):
    files = {}
    for path in folder.iterdir():
        if path.is_file() and path.suffix.lower() == '.csv' and not path.name.startswith(('.', '~$')):
            name = unicodedata.normalize('NFC', path.stem)
            if not name.strip() or not name.isprintable() or name in files:
                raise SystemExit(f'Invalid or duplicate list name in {path}')
            files[name] = path
    if override:
        files['English Y5'] = Path(override)
    if not files:
        raise SystemExit(f'Add at least one CSV to {folder}')
    print('extension WordList {\n    static let allCases: [WordList] = [')
    for name in sorted(files, key=str.casefold):
        print(f'    WordList(rawValue: {literal(name)}, words: [')
        print(read_list(files[name]))
        print('    ]),')
    print('    ]\n}')


if __name__ == '__main__':
    generate(Path(sys.argv[1]), *sys.argv[2:])
