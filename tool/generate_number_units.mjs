// Pass the unpacked cldr-units-full 48.1.0 directory. Run from the repository root.
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

const root = process.argv[2];
const read = path => JSON.parse(readFileSync(join(root, path), 'utf8'));
if (read('package.json').version !== '48.1.0') throw Error('Expected CLDR 48.1.0');
const widths = ['short', 'long', 'narrow'];
const counts = ['other', 'zero', 'one', 'two', 'few', 'many'];
const simple = Intl.supportedValuesOf('unit');
const allowed = id => id.split('-per-').length <= 2 && id.split('-per-').every(u => simple.includes(u));
const example = read('main/en/units.json').main.en.units.long;
const keys = Object.keys(example).filter(key => allowed(key.slice(key.indexOf('-') + 1))).sort();
const ids = keys.map(key => key.slice(key.indexOf('-') + 1));
if (simple.some(id => !ids.includes(id))) throw Error('Missing a sanctioned unit');

const quote = s => JSON.stringify(s).replaceAll('$', '\\$');
function table() {
  const values = [], index = new Map();
  return {values, intern(value) {
    const key = JSON.stringify(value);
    if (!index.has(key)) { index.set(key, values.length); values.push(value); }
    return index.get(key);
  }};
}

const strings = table(), forms = table(), rows = table(), locales = new Map();
for (const locale of readdirSync(join(root, 'main')).sort()) {
  const unitData = Object.values(read('main/' + locale + '/units.json').main)[0].units;
  const byWidth = widths.map(width => {
    const data = unitData[width];
    const row = keys.map(key => {
      const unit = data[key];
      const other = unit?.['unitPattern-count-other'];
      if (!other) throw Error(locale + '/' + width + '/' + key);
      const texts = counts.map(c => unit['unitPattern-count-' + c] ?? other);
      const indices = texts.map((s, i) => i && s === other ? -1 : strings.intern(s));
      if (unit.perUnitPattern) indices.push(strings.intern(unit.perUnitPattern));
      while (indices.at(-1) === -1) indices.pop();
      return forms.intern(indices);
    });
    row.push(strings.intern(data.per.compoundUnitPattern));
    return rows.intern(row);
  });
  locales.set(locale, byWidth);
}
console.log('// Generated from Unicode CLDR 48.1.0 by tool/generate_number_units.mjs.');
console.log('// Unit forms are other, zero, one, two, few, many, and per-unit. Missing forms use other.');
console.log('const unitIds = <String, int>{');
for (const [i, id] of ids.entries()) console.log('  ' + quote(id) + ': ' + i + ',');
console.log('};\nconst unitLocales = <String, List<int>>{');
for (const [locale, row] of locales) {
  const parent = locale.slice(0, locale.lastIndexOf('-'));
  if (!locale.includes('-') || String(row) !== String(locales.get(parent)))
    console.log('  ' + quote(locale) + ': [' + row.join(', ') + '],');
}
console.log('};');
for (const [name, values] of [['unitWidths', rows.values], ['unitForms', forms.values]]) {
  console.log('const ' + name + ' = <List<int>>[');
  for (const row of values) console.log('  [' + row.join(', ') + '],');
  console.log('];');
}
console.log('const unitPatterns = <String>[');
for (const s of strings.values) console.log('  ' + quote(s) + ',');
console.log('];');
