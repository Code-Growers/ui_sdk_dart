import {spawnSync} from 'node:child_process';
import {resolve} from 'node:path';
import {fileURLToPath, pathToFileURL} from 'node:url';

const upstream = resolve(process.argv[2]);
const revision = spawnSync('git', ['-C', upstream, 'rev-parse', 'HEAD'], {encoding: 'utf8'}).stdout.trim();
if (revision !== '123792385d262fed6243714fc47d47025ed40097') throw Error('Expected the pinned upstream checkout');
const {computePlacement} = await import(pathToFileURL(resolve(upstream,'packages/core/src/foundation/platform/position.ts')));
const cases = [];
const rectangles = [
  [-80, -20, 10, 15], [6.4, 37, 31, 25], [86, 79.5, 44, 20],
  [190, 156, 70, 70], [34, 15, 190, 170], [76, 74, 0, 0],
];
for (const [x, y, width, height] of rectangles) {
  const anchor = {x,y,width,height};
  for (const [width, height] of [[0, 0],[45, 35],[120, 64],[240, 200]]) {
    const size = {width,height};
    for (const viewport of [{x:0,y:0,width:200,height:160},{x:20,y:10,width:150,height:105}]) {
      for (const side of ['top','right','bottom','left','start','end']) {
        for (const align of ['start','center','end']) {
          for (const [sideOffset,alignOffset,collisionPadding] of [[4,0,4],[8,12,5],[1,-90,0]]) {
            for (const rtl of [false,true]) {
              for (const inside of [false,true]) {
                const options = {side,align,sideOffset,alignOffset,collisionPadding,rtl,inside};
                cases.push({
                  anchor,size,viewport,options,
                  expected:computePlacement(anchor,size,viewport,options),
                });
              }
            }
          }
        }
      }
    }
  }
}
const result = spawnSync('dart',['run','tool/verify_popup_geometry.dart'],{
  cwd:fileURLToPath(new URL('../packages/ui_sdk_core/', import.meta.url)),
  input:JSON.stringify(cases),stdio:['pipe','inherit','inherit'],
});
if (result.error) throw result.error;
process.exitCode = result.status ?? 1;
