// Pass the unpacked cldr-numbers-full and cldr-core 48.1.0 directories.
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

const [numbers, core] = process.argv.slice(2);
const read = file => JSON.parse(readFileSync(file, 'utf8'));
for (const dir of [numbers, core]) {
  if (read(join(dir, 'package.json')).version !== '48.1.0') throw Error('Expected CLDR 48.1.0');
}
const byLocale = new Map();
const grouping = new Map();
for (const locale of readdirSync(join(numbers, 'main')).sort()) {
  const bundle = read(join(numbers, 'main', locale, 'numbers.json'));
  const data = Object.values(bundle.main)[0].numbers;
  const system = data.defaultNumberingSystem;
  const decimal = data['decimalFormats-numberSystem-' + system] ?? data['decimalFormats-numberSystem-latn'];
  const groups = decimal.standard.split('.')[0].split(',');
  grouping.set(locale, [Number(data.minimumGroupingDigits), groups.at(-1).length,
    groups.length > 2 ? groups.at(-2).length : groups.at(-1).length]);
  const symbols = data['symbols-numberSystem-' + system] ?? data['symbols-numberSystem-latn'];
  const patterns = data['miscPatterns-numberSystem-' + system] ?? data['miscPatterns-numberSystem-latn'];
  const separator = /^\{0\}(.+)\{1\}$/u.exec(patterns.range)?.[1];
  if (!separator) throw Error(locale + ': ' + patterns.range);
  byLocale.set(locale, [separator, symbols.approximatelySign ?? '~']);
}
console.log('// Generated from Unicode CLDR 48.1.0 by tool/generate_number_ranges.mjs.');
console.log('const numberRangeSymbols = <String, (String, String)>{');
for (const [locale, symbols] of byLocale) {
  const parent = locale.includes('-') ? locale.slice(0, locale.lastIndexOf('-')) : 'en';
  if (locale === 'en' || String(symbols) !== String(byLocale.get(parent))) {
    console.log('  ' + JSON.stringify(locale) + ': (' + symbols.map(x => JSON.stringify(x)).join(', ') + '),');
  }
}
console.log('};');
console.log('const numberGroupSizes = <String, (int, int, int)>{');
for (const [locale, sizes] of grouping) {
  const parent = locale.includes('-') ? locale.slice(0, locale.lastIndexOf('-')) : 'en';
  if (locale === 'en' || String(sizes) !== String(grouping.get(parent))) {
    console.log('  ' + JSON.stringify(locale) + ': (' + sizes.join(', ') + '),');
  }
}
console.log('};');
const forms = ['other','zero','one','two','few','many'];
const rules = read(join(core, 'supplemental', 'pluralRanges.json')).supplemental.plurals;
console.log('const numberRangePlurals = <String, Map<int, int>>{');
for (const [locale, rows] of Object.entries(rules)) {
  const values = [];
  for (const [key, result] of Object.entries(rows)) {
    const [, start, end] = /^pluralRange-start-(\w+)-end-(\w+)$/.exec(key);
    if (result !== 'other') values.push((forms.indexOf(start) * 6 + forms.indexOf(end)) + ': ' + forms.indexOf(result));
  }
  if (values.length) console.log('  ' + JSON.stringify(locale) + ': {' + values.join(', ') + '},');
}
console.log('};');

// Translate CLDR's cardinal predicates once. In particular, operand i is the
// integer digits before the decimal point, even when the fraction rounds up.
const cardinal = read(join(core, 'supplemental', 'plurals.json')).supplemental['plurals-type-cardinal'];
function predicate(atom) {
  const match = /^([niftve])(?: % (\d+))? (!?=) ([\d.,]+)$/.exec(atom);
  if (!match) throw Error(atom);
  const [, operand, modulus, operator, values] = match;
  const name = operand === 'n' ? 'i' : operand;
  const left = modulus ? name + ' % ' + modulus : name;
  const clauses = values.split(',').map(span => {
    const [lo, hi] = span.split('..');
    return hi ? '(' + left + ' >= ' + lo + ' && ' + left + ' <= ' + hi + ')' : left + ' == ' + lo;
  });
  const test = '(' + clauses.join(' || ') + ')';
  const whole = operand === 'n' ? '(t == 0 && ' + test + ')' : test;
  return operator === '!=' ? '!' + whole : whole;
}
const ruleSets = new Map(), localeRules = new Map();
for (const [locale, rows] of Object.entries(cardinal)) {
  const cases = [];
  for (const [label, definition] of Object.entries(rows)) {
    const condition = definition.split('@')[0].trim();
    if (!condition) continue;
    const expression = condition.split(' or ').map(or => '(' + or.split(' and ').map(predicate).join(' && ') + ')').join(' || ');
    cases.push('      if (' + expression + ') return ' + forms.indexOf(label.slice('pluralRule-count-'.length)) + ';');
  }
  const rule = cases.join('\n');
  if (!ruleSets.has(rule)) ruleSets.set(rule, ruleSets.size);
  localeRules.set(locale, ruleSets.get(rule));
}
console.log('const numberCardinalRules = <String, int>{');
for (const [locale, rule] of localeRules) console.log('  ' + JSON.stringify(locale) + ': ' + rule + ',');
console.log('};\nint numberCardinalForm(int? rule, int i, int v, int f, int t, int e) {\n  switch (rule) {');
for (const [predicates, index] of ruleSets) {
  if (predicates) console.log('    case ' + index + ':\n' + predicates + '\n      return 0;');
}
console.log('    default: return 0;\n  }\n}');
