// Empaqueta un módulo TypeScript y lo abre en Chrome, sin servidor, con la letra del juego cargada.
import { chromium } from 'playwright';
import { rolldown } from 'rolldown';
import { readFile } from 'node:fs/promises';

export async function openPage(entry) {
  const bundle = await rolldown({ input: entry });
  const { output } = await bundle.generate({ format: 'iife', name: 'content' });
  const browser = await chromium.launch({ channel: 'chrome' });
  const page = await browser.newPage();
  page.on('pageerror', e => { throw e; });
  await page.evaluate(async font => {
    const f = new FontFace('Fredoka', `url(data:font/ttf;base64,${font})`, { weight: '300 700' });
    document.fonts.add(await f.load());
  }, (await readFile('app/assets/fonts/Fredoka.ttf')).toString('base64'));
  await page.addScriptTag({ content: output[0].code });
  return { page, close: () => browser.close() };
}
export const fromDataUrl = url => Buffer.from(url.slice(url.indexOf(',') + 1), 'base64');
