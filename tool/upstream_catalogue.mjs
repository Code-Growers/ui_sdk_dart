// Run with Bun to import the pinned upstream TypeScript package directly.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const revision = '123792385d262fed6243714fc47d47025ed40097';
if (!process.argv[2]) throw new Error('Pass the path to the upstream checkout.');
const root = resolve(process.argv[2]);
const head = execFileSync('git', ['-C', root, 'rev-parse', 'HEAD'], {encoding: 'utf8'}).trim();
if (head !== revision) throw new Error('Expected upstream revision ' + revision);
const directory = resolve(root, 'packages/core');
const {exports: entries} = JSON.parse(readFileSync(resolve(directory, 'package.json'), 'utf8'));
// Optional parts ship as features from the renderer entry, like `tooltipArrow`.
// A primitive's public type includes their slots, so each one joins the
// primitive its name starts with.
const features = Object.entries(await import(pathToFileURL(resolve(directory, entries['./renderer'])).href))
  .filter(([, value]) => value?.slots);
const featureOwners = {toastProgress: 'toastRegion'};
const claimed = new Set();
const schemas = new Map();
const rows = [];
const helpers = [];
for (const [entry, source] of Object.entries(entries)) {
  if (!source.startsWith('./src/components/')) continue;
  const module = await import(pathToFileURL(resolve(directory, source)).href);
  for (const [name, primitive] of Object.entries(module)) {
    if (!primitive?.slots) {
      helpers.push([entry.slice(2),name]);
      continue;
    }
    const own = features.filter(([feature]) => feature in featureOwners
      ? featureOwners[feature] === name
      : feature.startsWith(name) && /^[A-Z]/.test(feature.slice(name.length)));
    for (const [feature] of own) {
      if (claimed.has(feature)) throw Error(feature + ' matches more than one primitive');
      claimed.add(feature);
    }
    const value = {...primitive, slots: {...primitive.slots}};
    for (const [feature, {slots}] of own) {
      for (const [slot, spec] of Object.entries(slots)) {
        if (slot in value.slots) throw Error(feature + ' redeclares ' + name + '.' + slot);
        value.slots[slot] = spec;
      }
    }
    schemas.set(name, value);
    const slots = Object.entries(value.slots).map(([slot, spec]) => {
      const props = Object.keys(spec.props ?? {});
      return props.length ? slot + '(' + props.join(', ') + ')' : slot;
    });
    rows.push([entry.slice(2), name, Object.keys(value.options ?? {}).join(', '), slots.join(' · ')]);
  }
}
const unclaimed = features.map(([feature]) => feature).filter(feature => !claimed.has(feature));
if (unclaimed.length) throw Error('No primitive for features ' + unclaimed.join(', '));
const lines = ['# Upstream public component catalogue', '',
  'Generated from the runtime exports of the pinned @ui-sdk/core package at `' + revision + '`. Each row lists one public primitive. Parentheses list the properties declared by a slot. Slots include those of the optional parts the renderer entry ships as features, like `tooltipArrow`. See [port coverage](COVERAGE.md) for implementation status.', '',
  '| Entry point | Primitive | Options | Slots |','| --- | --- | --- | --- |',
  ...rows.sort().map(row => '| ' + row.join(' | ') + ' |'), '',
  '## Other exported values', '', '| Entry point | Exports |','| --- | --- |'];
for (const entry of [...new Set(helpers.map(([entry]) => entry))].sort()) {
  lines.push('| ' + entry + ' | ' + helpers.filter(([key]) => key === entry).map(([,name])=>name).sort().join(', ') + ' |');
}
if (process.argv[3] === '--dart') {
  const custom = {
    snapPoints:'snapList', snapPoint:'snap', defaultSnapPoint:'snap', modalAbove:'snap',
    shortcut:'shortcut', checked:'checked', defaultChecked:'checked', pressed:'pressed', defaultPressed:'pressed', match:'boolOrText',
    autoHighlight:'autoHighlight', gamut:'gamut', capture:'boolOrText', pasteTarget:'string', pattern:'pattern',
    layout:'numberList', defaultLayout:'numberList', defaultSize:'size', minSize:'size', maxSize:'size',
    collapsedSize:'size', slidesPerPage:'autoNumber',
  };
  const q = JSON.stringify;
  function fields(primitive, props) {
    return '{' + Object.entries(props ?? {}).map(([key, spec]) => {
      let kind = spec.kind ?? spec;
      if (typeof kind === 'function') {
        if (key === 'modal') kind = kind('trap-focus') === 'trap-focus' ? 'modal' : 'pointerModal';
        else if (key === 'filter') kind = primitive + 'Filter';
        else if (key === 'value' || key === 'defaultValue') kind = {slider:'range',numberInput:'nullableNumber',tokenInput:'tokens'}[primitive];
        else kind = custom[key];
      }
      if (typeof kind !== 'string') throw Error('Unknown option type for ' + primitive + '.' + key);
      return q(key) + ':SchemaField(' + q(kind) +
        (spec.from ? ', from:' + q(spec.from) : '') + (spec.required ? ', required:true' : '') + ')';
    }).join(',') + '}';
  }
  const dart = ["part of 'primitive_schema.dart';", '', '// Generated by tool/upstream_catalogue.mjs --dart from ' + revision + '.', 'const primitiveSchemas = <String, PrimitiveSchema>{'];
  for (const [name, schema] of [...schemas].sort(([a],[b])=>a.localeCompare(b,'en'))) {
    const parts = Object.entries(schema.slots).map(([slot, value]) => q(slot) + ':' + fields(name,value.props));
    dart.push(q(name) + ': PrimitiveSchema(' + fields(name,schema.options) + ', {' + parts.join(',') + '}),');
  }
  dart.push('};');
  console.log(dart.join('\n'));
} else {
  console.log(lines.join('\n'));
}
