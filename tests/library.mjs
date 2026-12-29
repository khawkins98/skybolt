import assert from 'node:assert/strict'
import { chromium } from 'playwright'
import { mkdtempSync, readFileSync, rmSync, writeFileSync, copyFileSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { tmpdir } from 'node:os'
import { resolve, join } from 'node:path'
import { pathToFileURL } from 'node:url'
import { validate } from '../question-bank/validate.mjs'
import { select } from '../question-bank/select.mjs'

const work = mkdtempSync(join(tmpdir(), 'question-bank-test-'))
const dir = join(work, 'Question-bank')
const browser = await chromium.launch()
try {
  execFileSync('python3', ['-m', 'zipfile', '-e', 'build/Question-bank.zip', work])
  const file = join(dir, 'bank.json')
  const bank = JSON.parse(readFileSync(file, 'utf8'))
  validate(bank, { requireBoards: true })
  const items = bank.topics.flatMap((t) => t.items)
  const frames = items.flatMap((q) => q.boards)
  const audio = new Set(frames.map((f) => f.audio).filter(Boolean))
  const raw = JSON.parse(readFileSync('question-bank/bank.json', 'utf8'))
  for (const topic of raw.topics) {
    for (const q of topic.items) q.boards ??= items.find((i) => i.id === q.id).boards
  }
  assert.deepEqual(bank, raw)
  const page = await browser.newPage({ offline: true })
  const errors = []
  page.on('pageerror', (err) => errors.push(err.message))
  page.on('request', (req) => {
    if (!/^(file|data|blob):/.test(req.url())) errors.push(req.url())
  })
  const id = (name) => page.locator('#' + name)
  for (const path of [resolve('build/Question-library.html'), join(dir, 'index.html')]) {
    await page.goto(pathToFileURL(path).href)
    for (const width of [1280, 390, 320]) {
      await page.setViewportSize({ width, height: 820 })
      await id('board').evaluate((img) => img.decode())
      assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), width)
    }
    await id('topic').selectOption('e3-tile')
    await id('options').getByText('ch', { exact: true }).click()
    await page.waitForFunction(() => voice.currentTime > 0)
    assert.match(await id('result').innerText(), /chip/)
    await id('options').getByText('sh', { exact: true }).click()
    await id('check').click()
    assert.match(await id('result').innerText(), /That fits/)
    await id('year').selectOption('4')
    await id('subject').selectOption('Maths')
    assert.equal(await page.locator('#topic option[value="m4-percent"]').count(), 0)
    await id('bonus').check()
    await id('topic').selectOption('m4-percent')
    await id('level').selectOption('2')
    const request = page.waitForEvent('download')
    await id('download').click()
    const download = await request
    const saved = JSON.parse(readFileSync(await download.path(), 'utf8'))
    assert.deepEqual(
      saved,
      select(bank, { year: 4, subject: 'Maths', includeBonus: true, topicId: 'm4-percent', maxLevel: 2 }),
    )
    await id('topic').selectOption('m4-link')
    const start = await id('board').getAttribute('src')
    await id('advance').click()
    assert.notEqual(await id('board').getAttribute('src'), start)
    await id('advance').click()
    await id('advance').click()
    assert.equal(await id('board').getAttribute('src'), start)
    await id('next').click()
    await page.locator('summary').click()
    assert.match(await id('ref').innerText(), /m4-link-2/)
    await id('prev').click()
    await id('reset').click()
    assert.equal(await id('count').innerText(), select(bank).topics.flatMap((t) => t.items).length + ' questions')
    await page.evaluate(async () => {
      for (const { items } of bank.topics)
        for (const { boards } of items) {
          for (const frame of boards) {
            const image = new Image()
            image.src = source(frame.image)
            await image.decode()
            if (!image.naturalWidth || !image.naturalHeight) throw new Error(frame.image)
          }
        }
    })
  }
  // An extracted pack can grow without the game or its existing three-item topics.
  const topic = structuredClone(bank.topics.find((t) => t.id === 'm3-array'))
  topic.id = 'future-groups'
  topic.year = 5
  topic.items = topic.items.slice(0, 1)
  const q = topic.items[0]
  q.id = 'future-groups-1'
  q.boards.forEach((f, i) => {
    const image = 'boards/' + q.id + '-' + i + '.webp'
    copyFileSync(join(dir, f.image), join(dir, image))
    f.image = image
  })
  bank.topics.push(topic)
  writeFileSync(file, JSON.stringify(bank))
  execFileSync(process.execPath, ['rebuild.mjs', '--standalone'], { cwd: dir })
  await page.goto(pathToFileURL(join(dir, 'Question-library.html')).href)
  await id('year').selectOption('5')
  assert.equal(await id('count').innerText(), '1 question')
  await id('board').evaluate((img) => img.decode())
  assert.deepEqual(errors, [])
  console.log(
    'Both offline viewers, ' +
      items.length +
      ' questions, ' +
      frames.length +
      ' images, ' +
      audio.size +
      ' words, export and future-year rebuild passed.',
  )
} finally {
  await browser.close()
  rmSync(work, { recursive: true, force: true })
}
