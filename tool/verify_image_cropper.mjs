import {spawnSync} from 'node:child_process';
import {resolve} from 'node:path';
import {fileURLToPath, pathToFileURL} from 'node:url';

const upstream = resolve(process.argv[2]);
const revision = spawnSync('git', ['-C', upstream, 'rev-parse', 'HEAD'], {encoding:'utf8'}).stdout.trim();
if (revision !== '123792385d262fed6243714fc47d47025ed40097') throw Error('Expected the pinned upstream checkout');
const geometry = await import(pathToFileURL(resolve(upstream,'packages/core/src/components/image-cropper/image-cropper-geometry.ts')));
const cases = [];
for (const [width,height] of [[200,100],[97,143],[452,333]]) {
  for (const aspect of [undefined,1,1.5,.75]) {
    for (const frame of [false,true]) {
      const natural = {width,height};
      const limits = {aspect,minWidth:5,minHeight:3,maxZoom:8};
      const initial = geometry.initialCrop(natural,limits,frame ? 'frame':'box');
      const moves = [];
      for (const handle of ['move','nw','ne','sw','se','w','e','s','n']) {
        for (const [dx,dy] of [[3,6],[-12,2],[60,-5],[-100,-100],[200,200]]) {
          for (const keepRatio of [false,true]) {
            moves.push({handle,dx,dy,keepRatio,expected: geometry.resizeCrop(initial,natural,handle,dx,dy,limits,keepRatio)});
          }
        }
      }
      for (const zoom of [1,1.4,3.8,16]) {
        moves.push({zoom,expected:geometry.zoomCrop(initial,natural,zoom,limits)});
      }
      for (const direction of [1,-1]) {
        moves.push({direction,expected:geometry.rotateCrop(initial,natural,direction,limits)});
      }
      cases.push({width,height,limits,frame,initial,moves});
    }
  }
}
const result = spawnSync('dart',['run','tool/verify_image_cropper.dart'],{
  cwd:fileURLToPath(new URL('../packages/ui_sdk_core/',import.meta.url)),
  input:JSON.stringify(cases),stdio:['pipe','inherit','inherit'],
});
if(result.error) throw result.error;
process.exitCode = result.status ?? 1;
