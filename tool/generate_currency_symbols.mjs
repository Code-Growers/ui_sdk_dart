// Run with Node ICU 78.3 and the unpacked cldr-numbers-full 48.1.0 directory.
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

const root = process.argv[2];
const read = file => JSON.parse(readFileSync(join(root, file), 'utf8'));
if (read('package.json').version !== '48.1.0' || process.versions.icu !== '78.3') {
  throw Error('Expected CLDR 48.1.0 and ICU 78.3');
}
const quote = s => JSON.stringify(s).replaceAll('$', '\\$');
function table() {
  const values = [], ids = new Map();
  return {values, intern(value) {
    const key = JSON.stringify(value);
    if (!ids.has(key)) { ids.set(key, values.length); values.push(value); }
    return ids.get(key);
  }};
}

const templates = table(), styles = table(), rows = table(), special = table();
const locales = new Map();
const localeNames = readdirSync(join(root, 'main')).sort();
const codes = new Set(['XYZ']);
for (const locale of localeNames) {
  const bundle = read('main/' + locale + '/currencies.json');
  for (const code of Object.keys(Object.values(bundle.main)[0].numbers.currencies)) codes.add(code);
}

// Keep ICU's literal parts, including bidi marks around a currency or sign.
function template(parts) {
  const result = [];
  let inNumber = false;
  for (const {type, value} of parts) {
    if (['currency', 'minusSign', 'literal'].includes(type)) {
      result.push([type, type === 'currency' ? '' : value]);
    } else if (!inNumber) {
      result.push(['integer', '1']);
      inNumber = true;
    }
  }
  return templates.intern(result);
}

const byResolved = new Map();
for (const locale of localeNames) {
  const language = new Intl.NumberFormat([locale, 'en']).resolvedOptions().locale;
  if (!byResolved.has(language)) {
    const row = [];
    let fallback;
    for (const currency of codes) {
      const f = new Intl.NumberFormat(language, {style: 'currency', currency});
      const positive = f.formatToParts(1);
      const symbol = positive.find(p => p.type === 'currency').value;
      const style = styles.intern([positive, ...[-1, Infinity, -Infinity, NaN].map(n => f.formatToParts(n))].map(template));
      if (currency === 'XYZ') fallback = style;
      if (style !== fallback || symbol !== currency) row.push([currency, symbol === currency ? '' : symbol, style]);
    }
    const decimal = new Intl.NumberFormat(language);
    const magnitude = n => decimal.formatToParts(n).find(p => p.type !== 'literal');
    const nan = magnitude(NaN), infinity = magnitude(Infinity);
    byResolved.set(language, [rows.intern(row), fallback, special.intern([nan.type, nan.value, infinity.type, infinity.value])]);
  }
  locales.set(locale, byResolved.get(language));
}
console.log('// Generated from ICU 78.3 and Unicode CLDR 48.1.0 by tool/generate_currency_symbols.mjs.');
console.log('const currencyLocales = <String, (int, int, int)>{');
for (const [locale, row] of locales) {
  const parent = locale.includes('-') ? locale.slice(0, locale.lastIndexOf('-')) : 'en';
  if (locale === 'en' || String(row) !== String(locales.get(parent)))
    console.log('  ' + quote(locale) + ': (' + row.join(', ') + '),');
}
console.log('};\nconst localizedCurrencies = <Map<String, (String, int)>>[');
for (const row of rows.values) {
  console.log('  {' + row.map(([id, label, style]) => quote(id) + ': (' + quote(label) + ', ' + style + ')').join(', ') + '},');
}
console.log('];\nconst currencyStyles = <List<int>>[');
for (const row of styles.values) console.log('  [' + row.join(', ') + '],');
console.log('];\nconst currencySpecialValues = <(String, String, String, String)>[');
for (const row of special.values) console.log('  (' + row.map(quote).join(', ') + '),');
console.log('];\nconst currencyTemplates = <List<({String type, String value})>>[');
for (const row of templates.values) console.log('  [' + row.map(([type, value]) => '(type: ' + quote(type) + ', value: ' + quote(value) + ')').join(', ') + '],');
console.log('];');
