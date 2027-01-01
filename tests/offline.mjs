import { chromium } from 'playwright'
import { resolve } from 'node:path'
import { pathToFileURL } from 'node:url'
import { existsSync, mkdirSync, readFileSync } from 'node:fs'
import { strict as assert } from 'node:assert'
import { questions } from '../src/questions.ts'
import { nextQuestion } from '../src/practice.ts'
const source = 'godot/assets/questions'
const manifest = source + '/manifest.json'
const recorded = existsSync(manifest) ? JSON.parse(readFileSync(manifest, 'utf8')) : {}
const available = questions.filter((q) => recorded[q.id] === q.prompt && existsSync(source + '/' + q.id + '.mp3'))
const classic = 'godot/narration/index.json'
const lessons = existsSync(classic) ? JSON.parse(readFileSync(classic, 'utf8')) : {}
function lessonClip(text) {
  const name = lessons[text]
  const file = 'godot/narration/' + name
  if (name && existsSync(file)) return 'data:audio/mpeg;base64,' + readFileSync(file, 'base64')
}
const packed = new Set(
  Array.from(
    readFileSync('dist/Skybolt.html', 'utf8').matchAll(/data:audio\/mpeg;base64,([A-Za-z0-9+/=]+)/g),
    (match) => match[1],
  ),
)
for (const q of questions) {
  const name = q.id + '.mp3'
  assert.equal(existsSync('dist/audio/' + name), available.includes(q), name)
  if (available.includes(q)) assert.ok(packed.has(readFileSync(source + '/' + name, 'base64')), name)
}

const lessonLines = new Set([
  'Choice 1.',
  'Choice 2.',
  'Choice 3.',
  ...questions.flatMap((q) => [q.hint, q.example, ...(q.target ? [] : q.choices)]),
])
for (const text of lessonLines) {
  const name = lessons[text]
  if (!name || !existsSync('godot/narration/' + name)) continue
  assert.ok(existsSync('dist/audio/narration-' + name), name)
  assert.ok(packed.has(readFileSync('godot/narration/' + name, 'base64')), name)
}

const browser = await chromium.launch()
const page = await browser.newPage({ offline: true })
const problems = []
page.on('pageerror', (err) => problems.push(err))
page.on('request', (req) => {
  if (!req.url().startsWith('file:') && !req.url().startsWith('data:')) problems.push(req.url())
})
page.on('requestfailed', (req) => problems.push(req.url().slice(0, 100)))
async function checkNarration(q) {
  // Observe real playback in an isolated profile. No system voice is needed.
  const test = await browser.newPage({ offline: true })
  test.on('pageerror', (err) => problems.push(err))
  await test.goto(pathToFileURL(resolve('dist/Skybolt.html')).href)
  await test.evaluate(() => {
    window.spoken = []
    if (window.speechSynthesis)
      window.speechSynthesis.speak = (utterance) => {
        window.spoken.push(utterance.text)
        utterance.onend?.()
      }
    const play = HTMLMediaElement.prototype.play
    window.plays = 0
    HTMLMediaElement.prototype.play = function () {
      if (window.monitor) {
        window.spoken.push(this.src)
        this.playbackRate = 4
      }
      window.lastClip = this
      window.plays++
      return play.call(this)
    }
  })
  const power = { Maths: 'speed', English: 'shield', Science: 'jump' }[q.subject]
  await test.click('#classroom')
  await test.click('#year' + q.year)
  await test.click('#pick-' + power)
  await test.selectOption('#topic', { label: q.topic })
  for (const prior of questions.filter(
    (item) => item.subject === q.subject && item.year === q.year && item.topic === q.topic,
  )) {
    if (prior === q) break
    const options = await test.locator('.answer span').allTextContents()
    await test.click('#a' + options.indexOf(prior.choices[prior.correct]))
    await test.click('#another')
  }
  assert.equal(await test.textContent('.prompt'), q.prompt)
  await test.waitForFunction(() => window.lastClip.currentTime > 0)
  const expected = 'data:audio/mpeg;base64,' + readFileSync(source + '/' + q.id + '.mp3', 'base64')
  assert.ok(await test.evaluate((url) => window.lastClip.src === url, expected))
  const initial = await test.evaluate(() => window.plays)
  await test.click('#model')
  assert.equal(await test.evaluate(() => window.plays), initial, 'Support must not replay a prompt')
  await test.click('#read')
  assert.equal(await test.evaluate(() => window.plays), initial + 1)
  assert.ok(await test.evaluate((url) => window.lastClip.src === url && !window.spoken.length, expected))
  const choices = q.target ? [] : await test.locator('.answer span').allTextContents()
  const parts = [q.example, ...choices.flatMap((choice, i) => ['Choice ' + (i + 1) + '.', choice])]
  const canRead = parts.every(lessonClip) || (await test.evaluate(() => Boolean(window.speechSynthesis)))
  assert.equal(await test.locator('#read-more').count(), Number(canRead))
  if (canRead) {
    await test.evaluate(() => {
      window.monitor = true
    })
    await test.click('#read-more')
    await test.waitForFunction((count) => window.spoken.length >= count, parts.length)
    const expectedParts = parts.map(
      (text) =>
        lessonClip(text) ??
        text
          .replaceAll('×', ' times ')
          .replaceAll('÷', ' divided by ')
          .replaceAll('___', ' blank ')
          .replaceAll('−', ' minus '),
    )
    assert.ok(
      await test.evaluate(
        (lines) => lines.length === window.spoken.length && lines.every((line, i) => line === window.spoken[i]),
        expectedParts,
      ),
      'Clue and available choices follow visible numbering, preferring recordings',
    )
    if (choices.length && parts.every(lessonClip)) {
      // A broken example must not silence the recorded choices that follow.
      for (const hasReader of [true, false]) {
        await test.evaluate((reader) => {
          window.spoken = []
          if (reader) {
            window.speechSynthesis.speak = (utterance) => utterance.onerror?.({ error: 'voice-unavailable' })
          } else {
            Object.defineProperty(window, 'speechSynthesis', { value: undefined })
          }
          const play = HTMLMediaElement.prototype.play
          HTMLMediaElement.prototype.play = function () {
            HTMLMediaElement.prototype.play = play
            return Promise.reject(new Error('Example unavailable'))
          }
        }, hasReader)
        await test.click('#read-more')
        await test.waitForFunction(() => window.spoken.length >= 2)
        assert.ok(await test.evaluate((url) => window.spoken[1] === url, expectedParts[2]))
      }
    }
  }
  await test.click('#read')
  await test.click('#close')
  assert.ok(await test.evaluate(() => window.lastClip.paused))
  await test.close()
}

// The built game should offer each year and subject in this order when every answer is right.
const sequence = [3, 4].flatMap((year) =>
  ['Maths', 'English', 'Science'].flatMap((subject) => {
    const pool = questions.filter((q) => q.year === year && q.subject === subject)
    const log = []
    for (const _ of pool) log.push({ id: nextQuestion(pool, log).id, help: 'solo' })
    return log.map(({ id }) => pool.find((q) => q.id === id))
  }),
)
assert.equal(new Set(sequence).size, questions.length)

mkdirSync('test-results', { recursive: true })
try {
  const examples = [available.find((q) => !q.target), available.find((q) => q.target)]
  for (const q of examples) if (q) await checkNarration(q)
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
          if (document.getElementById('read') || document.getElementById('read-more')) issues.push(q.id + ' mute')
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
  }, sequence)
  assert.deepEqual(results, [])
  await page.reload()
  assert.equal(await page.textContent('#total'), '900')
  assert.deepEqual(problems, [])
  console.log(
    available.length +
      ' embedded prompts, offline artwork, menu bounds, all 180 choices and explanations, six question sequences and local progress passed.',
  )
} finally {
  await browser.close()
}
