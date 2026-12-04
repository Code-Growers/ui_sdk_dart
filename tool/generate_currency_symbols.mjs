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

const templates = table(), styles = table(), labels = table(), layouts = table(), configurations = table(), variants = table();
const systems = Intl.supportedValuesOf('numberingSystem');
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
    if (['currency', 'minusSign', 'literal', 'approximatelySign'].includes(type)) {
      result.push([type, type === 'currency' ? '' : value]);
    } else if (!inNumber) {
      result.push(['integer', '1']);
      inNumber = true;
    }
  }
  return templates.intern(result);
}

function currencyStyle(language, numberingSystem, currency) {
  const f = new Intl.NumberFormat(new Intl.Locale(language, {numberingSystem}), {style:'currency', currency});
  const positive = f.formatToParts(1);
  const symbol = positive.find(p => p.type === 'currency').value;
  const style = styles.intern([positive, ...[-1, Infinity, -Infinity, NaN].map(n => f.formatToParts(n)),
    ...[1,-1,Infinity,-Infinity].map(n=>f.formatRangeToParts(n,n))].map(template));
  return [symbol, style];
}

// A currency can have a different position and surrounding space when the
// numbering system changes. Probe each distinct currency boundary in the
// locale, then store a complete currency row for each different result.
function boundaries(symbol) {
  const category = c => /\p{Letter}/u.test(c) ? 'letter'
    : /\p{Symbol}/u.test(c) ? 'symbol' : c;
  const chars = [...symbol];
  return [category(chars[0]), category(chars.at(-1))];
}
function localeVariants(language) {
  const {numberingSystem} = new Intl.NumberFormat(language).resolvedOptions();
  const examples = new Map();
  for (const code of codes) {
    const [label, style] = currencyStyle(language, numberingSystem, code);
    const key = JSON.stringify([style, ...boundaries(label)]);
    if (!examples.has(key)) examples.set(key,code);
  }
  const seen = new Map(), systemRows = [];
  for (const system of systems) {
    const key = JSON.stringify([...examples.values()].map(code => currencyStyle(language, system, code)));
    if (!seen.has(key)) {
      let fallback;
      const labelRow = [], layoutRow = [];
      for (const code of codes) {
        const [label, style] = currencyStyle(language, system, code);
        if (code === 'XYZ') fallback = style;
        if (label !== code) labelRow.push([code, label]);
        if (style !== fallback) layoutRow.push([code, style]);
      }
      seen.set(key, configurations.intern([labels.intern(labelRow), layouts.intern(layoutRow), fallback]));
    }
    systemRows.push(seen.get(key));
  }
  const counts = new Map();
  for (const row of systemRows) counts.set(row,(counts.get(row) ?? 0)+1);
  const common = [...counts].sort((a,b)=>b[1]-a[1])[0][0];
  const exceptions = systems.flatMap((s,i)=>systemRows[i]===common?[]:[[s,systemRows[i]]]);
  return [common, variants.intern(exceptions)];
}
const byResolved = new Map();
for (const locale of localeNames) {
  const language = new Intl.NumberFormat([locale, 'en']).resolvedOptions().locale;
  if (!byResolved.has(language)) byResolved.set(language,localeVariants(language));
  locales.set(locale, byResolved.get(language));
}
console.log('// Generated from ICU 78.3 and Unicode CLDR 48.1.0 by tool/generate_currency_symbols.mjs.');
console.log('const currencyLocales = <String, (int, int)>{');
for (const [locale, row] of locales) {
  const parent = locale.includes('-') ? locale.slice(0, locale.lastIndexOf('-')) : 'en';
  if (locale === 'en' || String(row) !== String(locales.get(parent)))
    console.log('  ' + quote(locale) + ': (' + row.join(', ') + '),');
}
console.log('};\nconst currencyVariants = <Map<String,int>>[');
for (const row of variants.values) console.log('  {' + row.map(([s,id])=>quote(s)+': '+id).join(', ')+'},');
console.log('];\nconst currencyConfigurations = <(int, int, int)>[');
for (const row of configurations.values) console.log('  (' + row.join(', ') + '),');
console.log('];\nconst localizedCurrencies = <Map<String, String>>[');
for (const row of labels.values) console.log('  {' + row.map(([id,label])=>quote(id)+': '+quote(label)).join(', ') + '},');
console.log('];\nconst currencyLayoutOverrides = <Map<String,int>>[');
for (const row of layouts.values) console.log('  {' + row.map(([id,style])=>quote(id)+': '+style).join(', ') + '},');
console.log('];\nconst currencyStyles = <List<int>>[');
for (const row of styles.values) console.log('  [' + row.join(', ') + '],');
console.log('];\nconst currencyTemplates = <List<({String type, String value})>>[');
for (const row of templates.values) console.log('  [' + row.map(([type, value]) => '(type: ' + quote(type) + ', value: ' + quote(value) + ')').join(', ') + '],');
console.log('];');
