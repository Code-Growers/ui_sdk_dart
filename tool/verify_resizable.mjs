import { spawnSync } from 'node:child_process';
import { resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const upstream = resolve(process.argv[2]);
const revision = spawnSync('git', ['-C', upstream, 'rev-parse', 'HEAD'], {encoding:'utf8'}).stdout.trim();
if (revision !== 'f59feeae7bce840df045dd9ea57f2fa475986001') throw Error('Expected the pinned upstream checkout');
const {constraintsOf, initialLayout, resizeAt, handleBounds} = await import(pathToFileURL(resolve(upstream,'packages/core/src/components/resizable/resizable-layout.ts')));
const cases = [];
for (const minSize of [0, 12, 25]) {
  for (const maxSize of [45, 75, 100]) {
    for (const collapsedSize of [0, 5]) {
      for (const collapsible of [false, true]) {
        for (const locked of [false, true]) {
          const panels = [
            {minSize: 10, defaultSize: 35, maxSize},
            {minSize, defaultSize: 30, collapsible, collapsedSize},
            {minSize: 10, collapsible: true},
          ];
          const rules = panels.map(p => constraintsOf(p, 100));
          const layout = initialLayout(rules);
          const locks = [false, locked];
          for (const handle of [0, 1]) {
            if (locks[handle]) continue;
            const bounds = handleBounds(layout, rules, handle, locks);
            const moves = [];
            for (let delta = -100; delta <= 100; delta += 2.5) {
              moves.push([delta, resizeAt(layout,rules,handle,delta,0.5,locks)]);
            }
            cases.push({panels, locks, handle, layout, bounds, moves});
          }
        }
      }
    }
  }
}
const result = spawnSync('dart',['run','tool/verify_resizable.dart'],{
  cwd:fileURLToPath(new URL('../packages/ui_sdk_core/',import.meta.url)),
  input:JSON.stringify(cases),stdio:['pipe','inherit','inherit'],
});
if(result.error) throw result.error;
process.exitCode = result.status ?? 1;
