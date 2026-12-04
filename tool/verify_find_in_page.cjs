// Run with Electron after resolving the Jaspr package dependencies:
// electron tool/verify_find_in_page.cjs
const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const { mkdtempSync, rmSync, writeFileSync } = require('node:fs');
const { isDeepStrictEqual } = require('node:util');
const { tmpdir } = require('node:os');
const { join, resolve } = require('node:path');
const { setTimeout: delay } = require('node:timers/promises');
const { app, BrowserWindow } = require('electron');

const directory = mkdtempSync(join(tmpdir(), 'ui-sdk-find-'));
app.setPath('userData', join(directory, 'profile'));
app.on('quit', () => rmSync(directory, { recursive: true, force: true }));

async function waitFor(check, description) {
  const deadline = Date.now() + 5000;
  while (!await check()) {
    if (Date.now() >= deadline) throw Error(description);
    await delay(25);
  }
}

function search(contents, needle) {
  return new Promise((resolve, reject) => {
    const timeout = setTimeout(() => {
      contents.off('found-in-page', result);
      reject(Error('Chromium did not finish searching for ' + needle));
    }, 5000);
    function result(_event, update) {
      if (!update.finalUpdate || update.requestId !== id) return;
      clearTimeout(timeout);
      contents.off('found-in-page', result);
      resolve(update.matches);
    }
    contents.on('found-in-page', result);
    const id = contents.findInPage(needle);
  });
}

async function verify() {
  execFileSync('dart', ['compile', 'js', '--packages=.dart_tool/package_config.json',
    '-O1', '-o', join(directory, 'fixture.js'), 'tool/find_in_page_fixture.dart'], {
    cwd: resolve(__dirname, '../packages/ui_sdk_jaspr'), stdio: 'inherit',
  });
  const page = join(directory, 'index.html');
  writeFileSync(page, '<!doctype html><meta charset="utf-8"><body><script defer src="fixture.js"></script></body>');
  const window = new BrowserWindow({ show: false, webPreferences: { backgroundThrottling: false } });
  const contents = window.webContents;
  await window.loadFile(page);
  await waitFor(() => contents.executeJavaScript('!!document.querySelector("#details")'), 'Missing disclosure fixture');
  await contents.executeJavaScript(`
    window.searchEvents = [];
    document.addEventListener('beforematch', event => {
      window.searchEvents.push({id:event.target.id, trusted:event.isTrusted});
    }, true);
  `);
  for (const [component, id, first, second] of [
    ['accordion', 'sections-data-panel', 'Maple receipts', 'cedar invoices'],
    ['collapsible', 'details', 'Copper inventory', 'tin inventory'],
  ]) {
    const state = () => contents.executeJavaScript(`(() => {
      const panel = document.getElementById(${JSON.stringify(id)});
      const trigger = document.querySelector('[aria-controls="' + panel.id + '"]');
      return [panel.getAttribute('hidden'), trigger.getAttribute('aria-expanded'),
        window.searchEvents.filter(event => event.id === panel.id && event.trusted).length, document.documentElement.getAttribute('data-${component}-request')];
    })()`);
    assert.deepEqual(await state(), ['until-found', 'false', 0, null]);
    for (const [needle, expected] of [
      [first, ['until-found', 'false', 1, '1-findInPage']],
      [second, [null, 'true', 2, '2-findInPage']],
    ]) {
      assert.equal(await search(contents, needle), 1, needle);
      try {
        await waitFor(async () => isDeepStrictEqual(await state(), expected), component);
      } catch {
        assert.deepEqual(await state(), expected, component + ' after searching for ' + needle);
      }
      contents.stopFindInPage('clearSelection');
    }
    assert.equal(await contents.executeJavaScript("document.getElementById('sections-other-panel').getAttribute('hidden')"), 'until-found');
  }
  console.log('Chromium ' + process.versions.chrome + ' verified vetoed and accepted page searches for Accordion and Collapsible.');
}

app.whenReady().then(verify).then(() => app.quit()).catch(error => {
  console.error(error);
  app.exit(1);
});
