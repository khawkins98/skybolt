// Reproducible browser replays. Use the actual Vite game, clock and event handlers.
// Only ask WebGL to draw the frames we inspect, so a software GPU also works.
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { mkdirSync } from 'node:fs'
import { strict as assert } from 'node:assert'
import { questions } from '../src/questions.ts'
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
  const control = async () => {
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
  }
  await page.evaluate(control)
  const step = async (...values) => page.evaluate((v) => window.advance(...v), values)
  const click = async (selector) => page.locator(selector).click({ timeout: 10000 })
  const key = page.keyboard
  const focused = () => page.evaluate(() => document.activeElement.id)
  // Space is already down, so this press is an auto-repeat. Then let go.
  const releaseJump = async (title) => {
    await key.down('Space')
    await key.up('Space')
    assert.ok(await page.isVisible('#veil'), 'Releasing jump closed ' + title)
    assert.equal(await page.textContent('#heading'), title)
  }
  const queued = () => page.evaluate(() => JSON.parse(localStorage.getItem('skybolt-v1')).queue.speed)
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
  await key.down('Space')
  assert.ok((await step(300, true, true)).at(-1))
  await releaseJump('Finish line!')
  await shot('finish')
  await click('#again')
  await step(1)

  // Land on the book pad with jump held. The title has focus, not a button.
  await page.evaluate(() => Object.assign(window.session.match.player, window.session.match.pad))
  await key.down('Space')
  await step(20)
  await releaseJump('Classroom')
  assert.equal(await focused(), 'heading')
  await key.press('Tab')
  assert.equal(await focused(), 'year3')
  await key.press('Shift+Tab')
  assert.equal(await focused(), 'close')
  await key.press('Escape')
  assert.ok(await page.isHidden('#veil'))

  // Reloading during a round keeps the unused boost, and only one copy of it.
  await key.press('e')
  await click('#pick-speed')
  const prompt = await page.textContent('.prompt')
  const { choices, correct } = questions.find((q) => q.prompt === prompt)
  await page.locator('.answer span').getByText(choices[correct], { exact: true }).click()
  await click('#continue')
  await step(10, true)
  const left = await page.evaluate(() => window.session.match.boosts.speed)
  assert.ok(left > 0 && left < 22, 'Expected a partly used boost')
  assert.equal(await queued(), 0)
  // Another tab can save while this round is open. Closing this one must keep that.
  await page.evaluate(() => {
    const other = JSON.parse(localStorage.getItem('skybolt-v1'))
    const saved = { ...other, coins: 500, queue: { ...other.queue, jump: 22 } }
    localStorage.setItem('skybolt-v1', JSON.stringify(saved))
  })
  await page.reload()
  await page.waitForSelector('#sound svg')
  assert.equal(await queued(), left, 'Reloading during a round lost its boost')
  assert.equal(await page.textContent('#total'), '500', 'Closing an old tab wiped newer coins')
  await page.evaluate(control)
  await click('#play')
  assert.equal(await queued(), 0)
  await key.press('Escape')
  await click('#quit')
  await click('#leave')
  assert.equal(await queued(), left)
  await page.reload()
  await page.waitForSelector('#sound svg')
  assert.equal(await queued(), left)
  assert.equal(await page.textContent('#ready'), '+2')
  assert.equal(errors.length, 0)
} finally {
  await browser.close()
  await server.close()
}
