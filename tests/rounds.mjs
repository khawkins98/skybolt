// Reproducible browser replays. Use the actual Vite game, clock and event handlers.
// Only ask WebGL to draw the frames we inspect, so a software GPU also works.
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { mkdirSync } from 'node:fs'
import { strict as assert } from 'node:assert'
const server = await createServer({ server: { port: 5191 }, logLevel: 'error' })
await server.listen()
const browser = await chromium.launch({ args: ['--enable-unsafe-swiftshader', '--no-sandbox'] })
const page = await browser.newPage({ viewport: { width: 1100, height: 650 } })
const errors = []
page.on('pageerror', (err) => {
  errors.push(err)
  console.log(err)
})
page.on('console', (m) => {
  if (m.type() === 'error') console.log(m.text().slice(0, 200))
})
mkdirSync('test-results', { recursive: true })
const shot = async (n) => {
  await page.screenshot({ path: 'test-results/' + n + '.jpg', quality: 92 })
  console.log(n)
}
try {
  await page.goto(server.resolvedUrls.local[0])
  await page.waitForSelector('#sound svg')
  await page.evaluate(async () => {
    const { Game } = await import('/src/engine.ts')
    const original = Game.prototype.resume
    Game.prototype.resume = function () {
      window.session = this
      original.call(this)
      cancelAnimationFrame(this.frame)
    }
    const turn = (code, down) => window.dispatchEvent(new KeyboardEvent(down ? 'keydown' : 'keyup', { code }))
    window.advance = (steps, go = false, jump = false) => {
      const g = window.session
      if (go) turn('KeyW', true)
      for (let i = 0; i < steps; i++) {
        if (jump && i % 7 === 0) {
          turn('Space', true)
          turn('Space', false)
        }
        const skip = i < steps - 1
        const render = g.render
        if (skip) g.render = () => {}
        g.slow = 0
        g.animate(g.last + 100)
        g.render = render
        cancelAnimationFrame(g.frame)
        if (g.match.done) break
      }
      turn('KeyW', false)
      return [g.match.elapsed, g.match.player.z, g.match.blue, g.match.red, g.match.player.carry, g.match.done]
    }
  })
  const step = async (...values) => page.evaluate((v) => window.advance(...v), values)
  const click = async (selector) => page.locator(selector).click({ timeout: 10000 })
  await click('#play')
  await step(1)
  await shot('opening')
  await step(25, true)
  await shot('hurdle')
  await step(26, true, true)
  await shot('grab')
  await step(9, true)
  await shot('homeward')
  await step(45, true, true)
  await shot('delivery')
  assert.deepEqual((await step(220, true, true)).slice(2), [2, 0, false, true])
  await shot('win')
  await click('#home')
  await click('#run')
  await click('#play')
  await step(1)
  await shot('mirror')
  await step(37, true, true)
  await shot('mirrorrun')
  assert.ok((await step(300, true, true)).at(-1))
  await shot('finish')
  await click('#again')
  await step(1)
  assert.equal(errors.length, 0)
} finally {
  await browser.close()
  await server.close()
}
