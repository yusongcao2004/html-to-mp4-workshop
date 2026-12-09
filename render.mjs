import { mkdir, open, rmdir, unlink } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { join } from 'node:path';
import drawOrbit from './scene.js';

const require = createRequire(import.meta.url);
class Unavailable extends Error {}

function missingCanvasBinding(error) {
  if (!error.message.startsWith('Cannot find native binding.') || !error.cause) return false;
  // The native loader chains the failures for each binary it tried.
  for (let cause = error.cause; cause; cause = cause.cause) {
    if (cause.code !== 'MODULE_NOT_FOUND' ||
        !/^Cannot find module '(?:@napi-rs\/canvas-[\w-]+|\.\/skia\.[\w.-]+\.node)'/.test(cause.message)) return false;
  }
  return true;
}

function dependency(name) {
  let path;
  try {
    path = require.resolve(name);
  } catch (error) {
    if (error.code !== 'MODULE_NOT_FOUND') throw error;
    throw new Unavailable(`Cannot find ${name}. Install it locally or set NODE_PATH.`);
  }
  try {
    return require(path);
  } catch (error) {
    if (name === '@napi-rs/canvas' && missingCanvasBinding(error)) {
      throw new Unavailable('Canvas is missing its native binary for this platform.');
    }
    throw error;
  }
}

async function browserRenderer() {
  const { chromium } = dependency('playwright');
  let browser;
  try {
    browser = await chromium.launch({ timeout: 10000 });
  } catch (error) {
    if (/Executable doesn't exist/.test(error.message)) {
      throw new Unavailable('The Playwright Chromium executable is missing.');
    }
    if (/Host system is missing dependencies|error while loading shared libraries/.test(error.message)) {
      throw new Unavailable('Chromium is missing a required system library.');
    }
    if (/bootstrap_check_in[^\n]*Permission denied/.test(error.message)) {
      throw new Unavailable('The macOS sandbox denied Chromium startup (bootstrap_check_in).');
    }
    throw error;
  }
  try {
    const page = await browser.newPage({ viewport: { width: 640, height: 360 }, deviceScaleFactor: 1 });
    page.setDefaultTimeout(5000);
    await page.route(/^https?:/, route => route.abort());
    await page.goto(new URL('./scene.html', import.meta.url).href);
    await page.addStyleTag({ content: '#scrubber { display: none; }' });
    const canvas = page.locator('canvas');
    return {
      async frame(time) {
        await page.evaluate(seconds => window.drawFrame(seconds), time);
        return canvas.screenshot({ type: 'png' });
      },
      close: () => browser.close(),
    };
  } catch (error) {
    await browser.close();
    throw error;
  }
}

function nativeRenderer() {
  const { createCanvas } = dependency('@napi-rs/canvas');
  const canvas = createCanvas(640, 360);
  const ctx = canvas.getContext('2d');
  return {
    frame(time) {
      drawOrbit(ctx, time);
      return canvas.toBuffer('image/png');
    },
    close() {},
  };
}

async function render() {
  const [directory, rate = '20', count, engine = 'auto'] = process.argv.slice(2);
  const fps = Number(rate);
  const frames = count === undefined ? 10 * fps : Number(count);
  const decimal = /^[1-9]\d*$/;
  if (!directory || process.argv.length > 6 || !['browser', 'canvas', 'auto'].includes(engine) ||
      !decimal.test(rate) || fps > 60 ||
      (count !== undefined && !decimal.test(count)) || frames > 10 * fps) {
    throw new Error('Usage: node render.mjs NEW_DIR [FPS [FRAME_COUNT [auto|browser|canvas]]]');
  }
  let renderer;
  let used = engine;
  if (engine !== 'canvas') {
    try {
      renderer = await browserRenderer();
      used = 'browser';
    } catch (error) {
      if (engine === 'browser' || !(error instanceof Unavailable)) throw error;
      console.error(`SKIP: ${error.message} Trying the shared drawing with native Canvas.`);
    }
  }
  if (!renderer) {
    renderer = nativeRenderer();
    used = 'canvas';
  }

  try {
    await mkdir(directory);
    const written = [];
    try {
      for (let i = 0; i < frames; i++) {
        const path = join(directory, `frame-${String(i).padStart(6, '0')}.png`);
        const png = await renderer.frame(i / fps);
        const file = await open(path, 'wx');
        written.push(path);
        try {
          await file.writeFile(png);
        } finally {
          await file.close();
        }
      }
    } catch (error) {
      for (const path of written) await unlink(path);
      await rmdir(directory);
      throw error;
    }
  } finally {
    await renderer.close();
  }
  console.log(`Rendered ${frames} frames at ${fps} fps with ${used}.`);
}

render().catch(error => {
  console.error(error.message);
  process.exitCode = error instanceof Unavailable ? 77 : 1;
});
