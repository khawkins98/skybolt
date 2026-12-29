import assert from 'node:assert/strict'
import { chromium } from 'playwright'
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync, copyFileSync } from 'node:fs'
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
  const workflow = readFileSync(join(dir, 'learning-game-workflow.md'), 'utf8')
  assert.equal(workflow, readFileSync('docs/learning-game-workflow.md', 'utf8'))
  for (const [, path] of workflow.matchAll(/\]\((?!https?:)([^)]+)\)/g)) {
    assert.deepEqual(readFileSync(join(dir, path)), readFileSync(join('docs', path)))
  }
  const file = join(dir, 'bank.json')
  const bank = JSON.parse(readFileSync(file, 'utf8'))
  validate(bank, { requireBoards: true })
  const items = bank.topics.flatMap((t) => t.items)
  const frames = items.flatMap((q) => q.boards)
  const audio = new Set(frames.map((f) => f.audio).filter(Boolean))
  const recorded = Object.fromEntries(items.filter((q) => q.narration).map((q) => [q.id, q.prompt]))
  const sidecar = join(dir, 'questions/manifest.json')
  assert.deepEqual(JSON.parse(readFileSync(sidecar, 'utf8')), recorded)
  // Use only the shipped scripts and resolve media from outside the game and pack.
  const practice = () =>
    execFileSync(process.execPath, [join(dir, 'practice.mjs')], { cwd: work, encoding: 'utf8', stdio: 'pipe' })
  const sample = practice()
  assert.match(sample, /m4-link-1 .*boards\/m4-link-1-0\.webp/)
  assert.match(sample, /sh \| ch \| l\nPreview ship boards\/e3-tile-1-3\.webp words\/ship\.wav/)
  assert.ok(sample.includes(items.find((q) => q.id === 'e3-tile-1').why))
  const raw = JSON.parse(readFileSync('question-bank/bank.json', 'utf8'))
  const manifest = 'godot/assets/questions/manifest.json'
  const prompts = existsSync(manifest) ? JSON.parse(readFileSync(manifest, 'utf8')) : {}
  for (const topic of raw.topics) {
    for (const q of topic.items) {
      if (q.boards) continue
      q.boards = items.find((i) => i.id === q.id).boards
      const narration = 'questions/' + q.id + '.mp3'
      const blend = 'blends/' + q.target + '.mp3'
      if (prompts[q.id] === q.prompt && existsSync('godot/assets/' + narration)) q.narration = narration
      if (q.tiles && existsSync('godot/assets/' + blend)) q.blend = blend
      for (const path of [q.narration, q.blend]) {
        if (path) assert.deepEqual(readFileSync(join(dir, path)), readFileSync('godot/assets/' + path))
      }
    }
  }
  assert.deepEqual(bank, raw)
  const unsafe = structuredClone(bank)
  unsafe.topics[0].items[0].narration = '../wrong.mp3'
  assert.throws(() => validate(unsafe), /narration/)
  delete unsafe.topics[0].items[0].narration
  unsafe.topics.find((t) => t.id === 'm3-array').items[0].blend = 'blends/m3-array-1.mp3'
  assert.throws(() => validate(unsafe), /blend/)
  const tile = structuredClone(bank)
  tile.topics.find((t) => t.id === 'e3-tile').items[0].boards[0].action = 'Advance'
  assert.throws(() => validate(tile), /tile frames/)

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
    for (const [field, button] of [
      ['narration', 'narrate'],
      ['blend', 'blend'],
    ]) {
      const t = bank.topics.find((t) => !t.bonus && t.items.some((q) => q[field]))
      if (!t) continue
      await id('topic').selectOption(t.id)
      const n = t.items.findIndex((q) => q[field])
      for (let i = 0; i < n; i++) await id('next').click()
      await id(button).click()
      await page.waitForFunction(
        (path) => voice.getAttribute('src') === source(path) && voice.currentTime > 0,
        t.items[n][field],
      )
      await id(button).click()
      assert.equal(await page.evaluate(() => voice.paused), true)
      await id(button).click()
      await id('reset').click()
      assert.equal(await page.evaluate(() => voice.paused), true)
    }
    await id('topic').selectOption('e3-tile')
    if (await id('narrate').isVisible()) await id('narrate').click()
    await id('options').getByText('ch', { exact: true }).click()
    assert.equal(await id('narrate').getAttribute('aria-pressed'), 'false')
    assert.equal(await page.evaluate(() => voice.getAttribute('src') === source(question.boards[1].audio)), true)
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
      const clips = new Set()
      for (const { items } of bank.topics)
        for (const { boards, narration, blend } of items) {
          if (narration) clips.add(narration)
          if (blend) clips.add(blend)
          for (const frame of boards) {
            if (frame.audio) clips.add(frame.audio)
            const image = new Image()
            image.src = source(frame.image)
            await image.decode()
            if (!image.naturalWidth || !image.naturalHeight) throw new Error(frame.image)
          }
        }
      const sample = new Audio()
      for (const path of clips) {
        await new Promise((resolve, reject) => {
          sample.onloadedmetadata = () =>
            Number.isFinite(sample.duration) && sample.duration > 0 ? resolve() : reject(new Error(path))
          sample.onerror = () => reject(new Error(path))
          sample.src = source(path)
        })
      }
    })
  }

  const edited = structuredClone(bank)
  const voiced = edited.topics.flatMap((t) => t.items).find((q) => q.narration)
  if (voiced) {
    voiced.prompt += ' Try again.'
    writeFileSync(file, JSON.stringify(edited))
    const rebuild = () => execFileSync(process.execPath, ['rebuild.mjs'], { cwd: dir, stdio: 'pipe' })
    assert.throws(rebuild, /stale narration/)
    assert.throws(practice, /stale narration/)
    delete voiced.narration
    writeFileSync(file, JSON.stringify(edited))
    rebuild()
    writeFileSync(file, JSON.stringify(bank))
    rmSync(sidecar)
    rebuild() // Legacy packs have no prompt manifest.
    writeFileSync(sidecar, JSON.stringify(recorded))
  }

  // An extracted pack can grow without the game or its existing three-item topics.
  const topic = structuredClone(bank.topics.find((t) => t.id === 'm3-array'))
  topic.year = Math.max(...bank.topics.map((t) => t.year)) + 1
  topic.id = 'future-groups-' + topic.year
  topic.items = topic.items.slice(0, 1)
  const q = topic.items[0]
  q.id = topic.id + '-1'
  delete q.narration
  delete q.blend
  q.boards.forEach((f, i) => {
    const image = 'boards/' + q.id + '-' + i + '.webp'
    copyFileSync(join(dir, f.image), join(dir, image))
    f.image = image
  })
  bank.topics.push(topic)
  writeFileSync(file, JSON.stringify(bank))
  execFileSync(process.execPath, ['rebuild.mjs', '--standalone'], { cwd: dir })
  await page.goto(pathToFileURL(join(dir, 'Question-library.html')).href)
  await id('year').selectOption(String(topic.year))
  assert.equal(await id('count').innerText(), '1 question')
  assert.equal(await id('narrate').isVisible(), false)
  assert.equal(await id('blend').isVisible(), false)
  await id('board').evaluate((img) => img.decode())
  assert.deepEqual(errors, [])
  console.log(
    'Both offline viewers, ' +
      items.length +
      ' questions, ' +
      frames.length +
      ' images, ' +
      audio.size +
      ' words, ' +
      items.filter((q) => q.narration).length +
      ' prompts, ' +
      items.filter((q) => q.blend).length +
      ' sound-out clips, export and future-year rebuild passed.',
  )
} finally {
  await browser.close()
  rmSync(work, { recursive: true, force: true })
}
