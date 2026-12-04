// Run with Node ICU 78.3 and the unpacked cldr-numbers-full 48.1.0 directory.
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

const root = process.argv[2];
const read = file => JSON.parse(readFileSync(file, 'utf8'));
if (read(join(root, 'package.json')).version !== '48.1.0' || process.versions.icu !== '78.3')
  throw Error('Expected CLDR 48.1.0 and ICU 78.3');

function table() {
  const values = [], ids = new Map();
  return { values, add(value) {
    const key = JSON.stringify(value);
    if (!ids.has(key)) { ids.set(key, values.length); values.push(value); }
    return ids.get(key);
  }};
}
const forms = ['other','zero','one','two','few','many','1'];
const patterns = table(), rows = table(), widths = table();
const ordinary = patterns.add('{0}');
const unscaled = rows.add([0,[ordinary]]);
function width(data, reference) {
  const groups = new Map();
  for (const [key, raw] of Object.entries(data)) {
    if (key.includes('-alt-')) continue;
    const [, magnitude, form] = /^(10+)-count-(\w+)$/.exec(key);
    const exponent = magnitude.length - 1;
    if (!groups.has(exponent)) groups.set(exponent, {});
    groups.get(exponent)[form] = raw;
  }
  const ids = [];
  for (let exp = 3; exp <= Math.max(...groups.keys()); exp++) {
    const group = groups.get(exp);
    if (!group) { ids.push(unscaled); continue; }
    let scale = 0;
    for (const pattern of Object.values(group)) {
      const zeros = pattern.match(/0+/)?.[0];
      if (pattern !== '0' && zeros) { scale = exp + 1 - zeros.length; break; }
    }
    // The full CLDR JSON includes inherited patterns at every magnitude.
    // ICU can stop at an earlier magnitude or leave a lower one unscaled.
    const referenceParts = reference.formatToParts(3 * 10 ** exp);
    const integer = referenceParts.filter(p => p.type === 'integer').map(p => p.value).join('');
    const actualScale = exp + 1 - [...integer].length;
    if (actualScale !== scale) {
      const previous = ids.at(-1) ?? unscaled;
      if (actualScale === 0 && !referenceParts.some(p => p.type === 'compact')) ids.push(unscaled);
      else if (rows.values[previous][0] === actualScale) ids.push(previous);
      else throw Error('Unexpected compact scale for ' + reference.resolvedOptions().locale + ' at 10^' + exp);
      continue;
    }
    const idsByForm = forms.map(form => {
      const raw = group[form];
      if (raw === undefined) return -1;
      const pattern = raw.replace(/0+/g, '{0}').replace(/'([^']|'')*'/g,
        s => s === "''" ? "'" : s.slice(1,-1).replaceAll("''","'"));
      return patterns.add(pattern);
    });
    for (let i=1; i<6; i++) if (idsByForm[i] === idsByForm[0]) idsByForm[i] = -1;
    while (idsByForm.at(-1) === -1) idsByForm.pop();
    ids.push(rows.add([scale,idsByForm]));
  }
  return widths.add(ids);
}
const main = join(root, 'main');
const locales = readdirSync(main).sort(), folders = new Set(locales);
const resolved = new Map(), defaults = new Map(), alternatives = new Map();
for (const locale of locales) {
  const tag = new Intl.NumberFormat([locale,'en']).resolvedOptions().locale;
  if (!resolved.has(tag)) {
    let source = tag;
    while (!folders.has(source)) source = source.includes('-') ? source.slice(0,source.lastIndexOf('-')) : 'en';
    const numbers = Object.values(read(join(main,source,'numbers.json')).main)[0].numbers;
    const variants = new Map();
    for (const [key, bundle] of Object.entries(numbers)) {
      if (!key.startsWith('decimalFormats-numberSystem-')) continue;
      const short = bundle.short?.decimalFormat;
      if (!short) continue;
      const system = key.split('-').at(-1);
      const currency = numbers['currencyFormats-numberSystem-' + system]?.short?.standard ??
        numbers['currencyFormats-numberSystem-latn'].short.standard;
      const probe = (style, compactDisplay) => new Intl.NumberFormat(tag, {
        style, currency:'USD', numberingSystem:system, notation:'compact', compactDisplay, useGrouping:false,
      });
      variants.set(system, [
        width(short, probe('decimal','short')),
        width(bundle.long?.decimalFormat ?? short, probe('decimal','long')),
        width(currency, probe('currency','short')),
      ]);

    }
    resolved.set(tag, variants);
  }
  const variants = resolved.get(tag), standard = variants.get('latn');
  defaults.set(locale, standard);
  for (const [system, pair] of variants) if (String(pair) !== String(standard)) {
    if (!alternatives.has(system)) alternatives.set(system, new Map());
    alternatives.get(system).set(locale,pair);
  }
}
const quote = s => JSON.stringify(s).replaceAll('$','\\$');
function localeRows(map, indent) {
  for (const [locale, pair] of map) {
    const parent = locale.includes('-') ? locale.slice(0,locale.lastIndexOf('-')) : 'en';
    if (locale === 'en' || String(pair) !== String(map.get(parent)))
      console.log(indent + quote(locale) + ': (' + pair.join(', ') + '),');
  }
}
console.log('// Generated from CLDR 48.1.0 by tool/generate_compact_numbers.mjs.');
console.log('const compactLocales = <String, (int, int, int)>{');
localeRows(defaults,'  ');
console.log('};\nconst compactNumberingVariants = <String, Map<String, (int, int, int)>>{');
for (const [system, map] of alternatives) {
  console.log('  '+quote(system)+': {'); localeRows(map,'    '); console.log('  },');
}
console.log('};\nconst compactWidths = <List<int>>[');
for (const row of widths.values) console.log('  ['+row.join(', ')+'],');
console.log('];\nconst compactMagnitudes = <(int, List<int>)>[');
for (const [scale, ids] of rows.values) console.log('  ('+scale+', ['+ids.join(', ')+']),');
console.log('];\nconst compactPatterns = <String>[');
for (const p of patterns.values) console.log('  '+quote(p)+',');
console.log('];');
