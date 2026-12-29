import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import bank from '../question-bank/bank.json' with { type: 'json' }
import { validate } from '../question-bank/validate.mjs'
import { previewWord, select } from '../question-bank/select.mjs'
import { questions, desktopActivities } from '../src/questions.ts'

test('both releases keep their published IDs, order, choices and teaching text', () => {
  validate(bank)
  for (const [file, items] of [
    ['bank', questions],
    ['visuals', desktopActivities],
  ] as const) {
    assert.deepEqual(items, JSON.parse(readFileSync('godot/assets/' + file + '.json', 'utf8')))
  }
  assert.equal(questions.length, 180)
  assert.equal(desktopActivities.length, 18)
})

test('both games get the authored spelling targets and preview metadata', () => {
  const source = new Map(bank.topics.flatMap((t) => t.items.map((q) => [q.id, q] as const)))
  for (const q of [...questions, ...desktopActivities]) {
    const item = source.get(q.id)!
    assert.equal(q.target, 'target' in item ? item.target : undefined, q.id)
    assert.deepEqual(q.tiles, 'tiles' in item ? item.tiles : undefined, q.id)
  }
})

test('cross-topic selections cap challenge, preserve familiar items and leave bonus opt-in', () => {
  const before = structuredClone(bank)
  const levels = [1, 2, 3].map((maxLevel) =>
    select(bank, { year: 4, skill: 'fractions.equivalence', maxLevel }).topics.flatMap((t) =>
      t.items.map((q) => q.id),
    ),
  )
  assert.deepEqual(levels[0], ['m4-link-1', 'm4-fractions-1'])
  assert.deepEqual(levels[1], ['m4-link-1', 'm4-link-2', 'm4-fractions-1', 'm4-fractions-2'])
  assert.equal(levels[2].length, 6)
  assert.equal(select(bank, { topicId: 'm4-percent' }).topics.length, 0)
  assert.equal(
    select(bank, { year: 4, subject: 'Maths', topicId: 'm4-percent', includeBonus: true }).topics.length,
    1,
  )
  assert.equal(select(bank, { year: 3, topicId: 'm4-percent', includeBonus: true }).topics.length, 0)
  assert.throws(() => select(bank, { maxLevel: 0 }), /maximum level/)
  assert.deepEqual(bank, before)
})

test('tile previews use original indices independent of a host display order', () => {
  const item = bank.topics.find((t) => t.id === 'e3-tile')!.items[0]
  assert.deepEqual(
    [2, 0, 1].map((n) => previewWord(item, n)),
    ['ship', 'chip', 'lip'],
  )
  assert.throws(() => previewWord(item, -1))
})

test('reject duplicate keys, broken support, invalid levels, wrong sound keys and incomplete exports', () => {
  const copy = () => structuredClone(bank)
  const duplicate = copy()
  duplicate.topics[0].items[0].id = duplicate.topics[1].items[0].id
  assert.throws(() => validate(duplicate), /duplicate ID/)
  const invalid = copy()
  const item = invalid.topics[0].items[0]
  item.level = 4
  assert.throws(() => validate(invalid), /level/)
  item.level = 1
  item.example = ' '
  assert.throws(() => validate(invalid), /support/)
  item.example = 'A worked example'
  item.correct = 0
  assert.throws(() => validate(invalid), /tile spelling/)
  assert.throws(() => validate(bank, { requireBoards: true }), /boards/)
})
