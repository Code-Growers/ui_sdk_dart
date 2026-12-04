// Run with Node ICU 78.3 and the unpacked cldr-numbers-full 48.1.0 directory.
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

const root = process.argv[2];
if (JSON.parse(readFileSync(join(root, 'package.json'))).version !== '48.1.0' || process.versions.icu !== '78.3')
  throw Error('Expected CLDR 48.1.0 and ICU 78.3');
const quote = s => JSON.stringify(s).replaceAll('$', '\\$');
function table() {
  const values = [], ids = new Map();
  return {values, intern(value) {
    const key = JSON.stringify(value);
    if (!ids.has(key)) { ids.set(key, values.length); values.push(value); }
    return ids.get(key);
  }};
}
const systems = Intl.supportedValuesOf('numberingSystem');
const templates = table(), profiles = table(), rows = table(), locales = new Map(), resolved = new Map();
function template(parts) {
  const result = [];
  for (const {type, value} of parts) {
    if (['integer','group','decimal','fraction'].includes(type)) {
      if (result.at(-1)?.[0] !== 'integer') result.push(['integer','1']);
    } else result.push([type,value]);
  }
  return templates.intern(result);
}
function grouping(tag, f, options, scale) {
  const groups = f.formatToParts(123456789.5/scale).filter(p=>p.type==='integer').map(p=>[...p.value].length);
  const primary = groups.at(-1), secondary = groups.at(-2) ?? primary;
  const auto = new Intl.NumberFormat(tag,options);
  let minimum = 1;
  while (minimum < 10 && !auto.formatToParts(10 ** (primary + minimum - 1)/scale).some(p=>p.type==='group')) minimum++;
  return [minimum,primary,secondary];
}
function profile(locale, numberingSystem) {
  const tag = new Intl.Locale(locale,{numberingSystem}).toString();
  const dec = new Intl.NumberFormat(tag, {useGrouping:'always'});
  const percent = new Intl.NumberFormat(tag,{style:'percent',useGrouping:'always'});
  const currency = new Intl.NumberFormat(tag,{style:'currency',currency:'USD',useGrouping:'always'});
  const decimalGroups = grouping(tag,dec,{},1);
  const percentGroups = grouping(tag,percent,{style:'percent'},100);
  const currencyGroups = grouping(tag,currency,{style:'currency',currency:'USD'},1);
  const parts = dec.formatToParts(123456789.5);
  const currencyParts = currency.formatToParts(123456789.5);
  const sep = (source, type) => source.find(p=>p.type===type)?.value ?? '';
  const between = dec.formatRangeToParts(1,2).find(p=>p.source==='shared' && p.type==='literal')?.value ?? '–';
  const approximate = dec.formatRangeToParts(1,1).find(p=>p.type==='approximatelySign')?.value ?? '~';
  const special = n => dec.formatToParts(n).find(p=>p.type!=='literal');
  const nan = special(NaN), infinity = special(Infinity);
  return profiles.intern([decimalGroups,percentGroups,currencyGroups,sep(parts,'group'),sep(parts,'decimal'),sep(currencyParts,'group'),sep(currencyParts,'decimal'),
    between,approximate,nan.type,nan.value,infinity.type,infinity.value,
    ...[dec,percent].flatMap(f=>[1,-1].map(n=>template(f.formatToParts(n))))]);
}
const dataLocales = new Map(), currencyCodes = new Map();
for (const locale of readdirSync(join(root, 'main')).sort()) {
  const {locale:lang, numberingSystem:defaultSystem} = new Intl.NumberFormat([locale,'en']).resolvedOptions();
  dataLocales.set(locale, lang);
  const language = lang.split('-')[0];
  if (!currencyCodes.has(language)) currencyCodes.set(language, new Set());
  const file = JSON.parse(readFileSync(join(root, 'main', locale, 'currencies.json')));
  for (const [code, currency] of Object.entries(Object.values(file.main)[0].numbers.currencies)) {
    if (currency.pattern || currency.decimal || currency.group) currencyCodes.get(language).add(code);
  }
  if (!resolved.has(lang)) {
    const indices = systems.map(system => profile(lang,system));
    const counts = new Map();
    for (const i of indices) counts.set(i,(counts.get(i) ?? 0)+1);
    const common = [...counts].sort((a,b)=>b[1]-a[1])[0][0];
    const variants = systems.flatMap((s,i)=>indices[i]===common?[]:[[s,indices[i]]]);
    resolved.set(lang,[defaultSystem, common, rows.intern(variants)]);
  }
  locales.set(locale,resolved.get(lang));
}
console.log('// Generated from ICU 78.3 and CLDR 48.1.0 by tool/generate_numbering_systems.mjs.');
console.log('const numberingDigits = <String, String>{');
for (const system of systems) {
  const f = new Intl.NumberFormat('en',{numberingSystem:system,useGrouping:false});
  const digits=Array.from({length:10},(_,i)=>f.format(i)).join('');
  if ([...digits].length!==10) throw Error(system);
  console.log('  '+quote(system)+': '+quote(digits)+',');
}
const supported = new Set([...locales.keys()].filter(locale =>
  new Intl.NumberFormat([locale + '-u-nu-arab','en']).resolvedOptions().numberingSystem === 'arab'
).map(locale => locale.split('-')[0]));
console.log('};\nconst numberingLanguages = <String>{');
console.log('  ' + [...supported].sort().map(quote).join(', ') + ',');
console.log('};\nconst numberingLanguageAliases = <String, String>{');
for (const length of [2,3]) {
  for (let i=0; i<26**length; i++) {
    const language=Array.from({length},(_,n)=>String.fromCharCode(97+Math.floor(i/26**(length-1-n))%26)).join('');
    const tag=new Intl.Locale(language).baseName;
    if (tag!==language && supported.has(tag.split('-')[0])) console.log('  '+quote(language)+': '+quote(tag)+',');
  }
}
console.log('};\nconst numberingLocaleOverrides = <String, String>{');
const overrides = new Map();
for (const [locale, data] of dataLocales) {
  let parent = locale;
  while (parent.includes('-')) {
    parent = parent.slice(0, parent.lastIndexOf('-'));
    if (overrides.has(parent)) break;
  }
  const inferred = overrides.get(parent) ?? (supported.has(locale.split('-')[0]) ? locale : 'en');
  if (data !== inferred) {
    overrides.set(locale, data);
    console.log('  ' + quote(locale) + ': ' + quote(data) + ',');
  }
}
console.log('};\nconst numberingLocales = <String, (String, int, int)>{');
for (const [locale,row] of locales) {
  const parent=locale.includes('-')?locale.slice(0,locale.lastIndexOf('-')):'en';
  if(locale==='en'||String(row)!==String(locales.get(parent)))
    console.log('  '+quote(locale)+': ('+quote(row[0])+', '+row[1]+', '+row[2]+'),');
}
console.log('};\nconst numberingVariants = <Map<String,int>>[');
for (const row of rows.values) console.log('  {'+row.map(([s,v])=>quote(s)+': '+v).join(', ')+'},');
console.log('];\nconst numberingProfiles = <({(int,int,int) decimalGroups, (int,int,int) percentGroups, (int,int,int) currencyGroups, String group, String decimal, String currencyGroup, String currencyDecimal, (String,String) range, (String,String) nan, (String,String) infinity, int positive, int negative, int percentPositive, int percentNegative})>[');
for (const [dg,pg,cg,g,d,moneyGroup,moneyDecimal,range,approx,nt,n,it,inf,p,m,pp,pm] of profiles.values)
  console.log(`  (decimalGroups: (${dg.join(', ')}), percentGroups: (${pg.join(', ')}), currencyGroups: (${cg.join(', ')}), group: ${quote(g)}, decimal: ${quote(d)}, currencyGroup: ${quote(moneyGroup)}, currencyDecimal: ${quote(moneyDecimal)}, range: (${quote(range)}, ${quote(approx)}), nan: (${quote(nt)}, ${quote(n)}), infinity: (${quote(it)}, ${quote(inf)}), positive: ${p}, negative: ${m}, percentPositive: ${pp}, percentNegative: ${pm}),`);
console.log('];\nconst numberingTemplates = <List<({String type, String value})>>[');
for (const row of templates.values) console.log('  ['+row.map(([t,v])=>'(type: '+quote(t)+', value: '+quote(v)+')').join(', ')+'],');
console.log('];');

// A currency can override both regional separators and the grouping pattern.
const currencyProfiles = table(), byCurrency = new Map();
for (const [locale, [,common,variants]] of resolved) {
  const ordinary = new Map(rows.values[variants]);
  for (const code of currencyCodes.get(locale.split('-')[0])) {
    if (!byCurrency.has(code)) byCurrency.set(code, new Map());
    const overrides = new Map();
    for (const system of systems) {
      const tag = new Intl.Locale(locale, {numberingSystem:system}).toString();
      const options = {style:'currency',currency:code,minimumFractionDigits:1,maximumFractionDigits:1};
      const format = new Intl.NumberFormat(tag, {...options,useGrouping:'always'});
      const parts = format.formatToParts(123456789.5);
      const group = parts.find(p=>p.type==='group')?.value ?? '';
      const decimal = parts.find(p=>p.type==='decimal')?.value ?? '';
      const sizes = grouping(tag, format, options, 1);
      const base = profiles.values[ordinary.get(system) ?? common];
      if (group !== base[5] || decimal !== base[6] || String(sizes) !== String(base[2])) {
        overrides.set(system,currencyProfiles.intern([group,decimal,sizes]));
      }
    }
    const row = overrides.size === systems.length && new Set(overrides.values()).size === 1
      ? [['*',overrides.values().next().value]] : [...overrides];
    byCurrency.get(code).set(locale,row);
  }
}
console.log('const currencyDigitProfiles = <({String group, String decimal, (int,int,int) groups})>[');
for (const [group,decimal,sizes] of currencyProfiles.values) {
  console.log('  (group: '+quote(group)+', decimal: '+quote(decimal)+', groups: ('+sizes.join(', ')+')),');
}
console.log('];\nconst currencyDigitLocales = <String, Map<String, Map<String,int>>>{');
for (const [code,records] of byCurrency) {
  if (![...records.values()].some(row => row.length)) continue;
  console.log('  '+quote(code)+': {');
  for (const [locale,row] of records) {
    let parent = locale;
    do { parent = parent.includes('-') ? parent.slice(0,parent.lastIndexOf('-')) : ''; }
    while (parent && !records.has(parent));
    if (JSON.stringify(row) === JSON.stringify(records.get(parent) ?? [])) continue;
    console.log('    '+quote(locale)+': {'+row.map(([k,v])=>quote(k)+': '+v).join(', ')+'},');
  }
  console.log('  },');
}
console.log('};');
