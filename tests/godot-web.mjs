import { strict as assert } from 'node:assert'
import { mkdirSync } from 'node:fs'
import { chromium } from 'playwright'
import { preview } from 'vite'

// Serve the exported files at a project path with the same headers as Pages.
const server = process.argv[2]
  ? null
  : await preview({
      configFile: false,
      base: '/skybolt/',
      build: { outDir: 'build/web' },
      preview: { host: '127.0.0.1', port: 0 },
    })
const url = process.argv[2] ?? `http://127.0.0.1:${server.httpServer.address().port}/skybolt/`
const browser = await chromium.launch({ args: ['--enable-unsafe-swiftshader'] })
const context = await browser.newContext({ viewport: { width: 480, height: 270 } })
const page = await context.newPage()
const errors = []
page.on('pageerror', (err) => errors.push(err.message))
page.on('console', (message) => {
  const text = message.text()
  if (/SCRIPT ERROR|RuntimeError|panicked at|failed to load.*(wasm|pck)/i.test(text)) errors.push(text)
})
page.on('response', (response) => {
  if (response.status() >= 400 && new URL(response.url()).origin === new URL(url).origin) {
    errors.push(`${response.status()} ${response.url()}`)
  }
})

const scale = 1 / 3 // The canvas UI uses 1440 × 810 design coordinates.
const at = (x, y) => [Math.round(x * scale), Math.round(y * scale)]
const click = (x, y) => page.mouse.click(...at(x, y))
async function pixel(x, y) {
  const [left, top] = at(x, y)
  const sample = await page.screenshot({ clip: { x: left, y: top, width: 1, height: 1 } })
  return page.evaluate(async (png) => {
    const image = await createImageBitmap(new Blob([Uint8Array.from(atob(png), (ch) => ch.charCodeAt(0))]))
    const canvas = new OffscreenCanvas(1, 1)
    const context = canvas.getContext('2d')
    context.drawImage(image, 0, 0)
    return [...context.getImageData(0, 0, 1, 1).data]
  }, sample.toString('base64'))
}

async function until(description, check) {
  const deadline = Date.now() + 90_000
  for (;;) {
    assert.deepEqual(errors, [], description)
    if (await check()) return
    assert.ok(Date.now() < deadline, `Timed out waiting for ${description}`)
    await page.waitForTimeout(600)
  }
}

const lobby = () =>
  until('the Turning Halls card in the lobby', async () => {
    const [r, g, b] = await pixel(691, 420)
    return b > 140 && r > 65 && r < 130 && g < 110
  })

async function goldAt(x, y) {
  const [r, g, b] = await pixel(x, y)
  return r > 235 && g > 185 && b < 100
}

function pointerLocked() {
  return page.evaluate(() => document.pointerLockElement === document.querySelector('#canvas'))
}

async function paused(name) {
  await until(`${name} to pause after loading`, async () => {
    await page.keyboard.press('p')
    return goldAt(520, 223)
  })
}

function savedMute() {
  return page.evaluate(async () => {
    const info = (await indexedDB.databases()).find(({ name }) => name === '/userfs')
    if (!info) return null
    return new Promise((resolve, reject) => {
      const request = indexedDB.open(info.name)
      request.onerror = () => reject(request.error)
      request.onsuccess = () => {
        const db = request.result
        const cursor = db.transaction('FILE_DATA').objectStore('FILE_DATA').openCursor()
        cursor.onerror = () => reject(cursor.error)
        cursor.onsuccess = () => {
          const row = cursor.result
          if (row && !row.key.endsWith('/skybolt_v2.json')) {
            row.continue()
          } else {
            db.close()
            resolve(row ? JSON.parse(new TextDecoder().decode(row.value.contents)).muted : null)
          }
        }
      }
    })
  })
}

try {
  await page.goto(url)
  assert.equal(await page.evaluate(() => crossOriginIsolated), false)
  await lobby()
  await click(1151, 54)
  await until('mute to be saved in IndexedDB', async () => (await savedMute()) === true)
  await page.reload()
  await lobby()
  await click(1151, 54)
  await until('the persisted mute setting to toggle off', async () => (await savedMute()) === false)
  await click(1151, 54)
  await until('mute to be saved again', async () => (await savedMute()) === true)
  console.log('The browser saved settings and restored them after reload.')

  const duplicate = await context.newPage()
  try {
    await duplicate.goto(url)
    await duplicate
      .getByText('Skybolt is already open in another tab.', { exact: false })
      .waitFor({ timeout: 30_000 })
  } finally {
    await duplicate.close()
  }
  await page.bringToFront()
  assert.equal(await savedMute(), true, 'A duplicate tab keeps the saved settings')
  console.log('A second tab cannot start a second copy of the profile.')

  await click(1255, 755)
  await until('the Classroom year buttons', () => goldAt(535, 285))
  await click(425, 428)
  await until('the question and first choice', async () => {
    const [r, g, b] = await pixel(1240, 380)
    return r > 200 && g > 215 && b > 225
  })
  assert.equal(await goldAt(900, 590), false, 'Check waits for a selection')
  await page.keyboard.press('1')
  await until('the Check answer button', () => goldAt(840, 588))
  await click(1030, 589)
  await until('the checked choice to clear', async () => !(await goldAt(840, 588)))
  await page.keyboard.press('Escape')
  await lobby()
  console.log('The exported Classroom lets a player select and then check an answer.')

  for (const [mode, x, y] of [
    ['Capture the Flag', 196, 511],
    ['Zombie Run', 551, 511],
    ['Adventure Mode', 196, 634],
    ['Turning Halls', 391, 391],
    ['Boss Battle', 978, 754],
  ]) {
    console.log(`Starting ${mode} in the Web export.`)
    await click(x, y)
    if (mode === 'Adventure Mode') {
      // Adventure uses absolute mouse aim, so use its pause menu to confirm launch.
      await paused(mode)
      await click(720, 223)
    } else {
      await until(`${mode} to capture the mouse after a click`, async () => {
        if (await pointerLocked()) return true
        await click(720, 405)
        return false
      })
    }
    await page.keyboard.down('w')
    await page.waitForTimeout(500)
    await page.keyboard.up('w')
    await paused(mode)
    await click(720, 632) // Leave match.
    await page.waitForTimeout(250)
    await click(583, 511) // Confirm.
    await lobby()
    console.log(`Played ${mode} in the Web export.`)
  }
  assert.deepEqual(errors, [])
} catch (error) {
  mkdirSync('test-results', { recursive: true })
  await page.screenshot({ path: 'test-results/godot-web-failure.png' }).catch(() => {})
  throw error
} finally {
  await browser.close()
  if (server) await new Promise((resolve) => server.httpServer.close(resolve))
}
