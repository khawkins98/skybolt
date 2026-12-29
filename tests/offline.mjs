import { chromium } from 'playwright'
import { resolve } from 'node:path'
import { pathToFileURL } from 'node:url'
import { mkdirSync } from 'node:fs'
import { strict as assert } from 'node:assert'
import { questions } from '../src/questions.ts'
const browser = await chromium.launch()
const page = await browser.newPage({ offline: true })
const problems = []
page.on('pageerror', (err) => problems.push(err))
page.on('request', (req) => {
  if (!req.url().startsWith('file:') && !req.url().startsWith('data:')) problems.push(req.url())
})
page.on('requestfailed', (req) => problems.push(req.url().slice(0, 100)))
mkdirSync('test-results', { recursive: true })
try {
  await page.goto(pathToFileURL(resolve('dist/Skybolt.html')).href)
  await page.evaluate(() => document.fonts.ready)
  for (const [width, height] of [
    [1280, 720],
    [1440, 900],
    [1024, 768],
    [1600, 730],
    [820, 540],
  ]) {
    await page.setViewportSize({ width, height })
    await page.screenshot({ path: 'test-results/menu-' + width + '.jpg', quality: 90 })
    assert.ok(
      await page.evaluate(() => {
        const pos = (id) => document.getElementById(id).getBoundingClientRect()
        return (
          pos('play').bottom < pos('controls').top &&
          pos('profile').bottom < document.querySelector('h1').getBoundingClientRect().top
        )
      }),
      'Layout conflict at ' + width,
    )
  }
  await page.setViewportSize({ width: 1280, height: 720 })
  await page.click('#sound')
  const results = await page.evaluate((bank) => {
    const issues = []
    const click = (id) => document.getElementById(id).click()
    for (const year of [3, 4]) {
      for (const [power, subject] of [
        ['speed', 'Maths'],
        ['shield', 'English'],
        ['jump', 'Science'],
      ]) {
        click('classroom')
        click('year' + year)
        click('pick-' + power)
        for (const q of bank.filter((x) => x.subject === subject && x.year === year)) {
          if (document.querySelector('.prompt').textContent !== q.prompt) issues.push(q.id + ' prompt')
          const buttons = Array.from(document.querySelectorAll('.answer span'))
          const i = buttons.findIndex((b) => b.textContent === q.choices[q.correct])
          if (i < 0) {
            issues.push(q.id + ' options')
            continue
          }
          click('a' + i)
          if (!document.querySelector('.why')?.textContent.includes(q.why)) issues.push(q.id + ' explanation')
          click('another')
        }
        click('close')
      }
    }
    return issues
  }, questions)
  assert.deepEqual(results, [])
  await page.reload()
  assert.equal(await page.textContent('#total'), '900')
  assert.deepEqual(problems, [])
  console.log(
    'Offline artwork, menu bounds, all 180 choices and explanations, six question sequences and local progress passed.',
  )
} finally {
  await browser.close()
}
