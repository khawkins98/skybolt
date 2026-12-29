import { test } from 'node:test'
import assert from 'node:assert/strict'
import { nextQuestion } from '../src/practice.ts'
import { questions, type Question } from '../src/questions.ts'
import type { Attempt } from '../src/views.ts'

const bank = questions.filter((q) => q.year === 3 && q.subject === 'Maths')
const solve = (q: Question, help: Attempt['help'] = 'solo'): Attempt => ({ id: q.id, help })

test('every subject, year and chosen topic offers all its examples before cycling', () => {
  for (const subject of ['Maths', 'English', 'Science']) {
    for (const year of [3, 4]) {
      const pool = questions.filter((q) => q.year === year && q.subject === subject)
      for (const topic of new Set(pool.map((q) => q.topic))) {
        const log: Attempt[] = []
        const items = pool.filter((q) => q.topic === topic)
        for (const q of items) {
          assert.equal(nextQuestion(pool, log, topic), q)
          log.push(solve(q, 'retry'))
        }
        assert.equal(nextQuestion(pool, log, topic), items[0])
      }
    }
  }
})

test('Auto uses the authored order, ignoring other subjects and years', () => {
  const log = questions.filter((q) => !bank.includes(q)).map((q) => solve(q, 'retry'))
  const sequence = [...bank, bank[0]]
  for (const q of sequence) {
    assert.equal(nextQuestion(bank, log), q)
    log.push(solve(q))
  }
})

test('leaving a chosen topic resumes Auto without skipping unseen items', () => {
  const log = [solve(bank[0]), solve(bank.at(-1)!)]
  assert.equal(nextQuestion(bank, log, ''), bank[1])
})

test('after a miss, offer a neighbour and then revisit the challenge after three other answers', () => {
  const log = [solve(bank[9], 'retry')]
  assert.equal(nextQuestion(bank, log), bank[10])
  log.push(solve(bank[10]))
  for (const q of [bank[0], bank[1], bank[9]]) {
    assert.equal(nextQuestion(bank, log), q)
    log.push(solve(q))
  }
  // An independent answer removes the priority to review that item.
  for (const q of bank.slice(2, 9)) {
    assert.equal(nextQuestion(bank, log), q)
    log.push(solve(q))
  }
})

test('using help on every question still leaves room for new material', () => {
  for (const help of ['hint', 'model', 'retry'] as const) {
    const log: Attempt[] = []
    for (let i = 0; i < bank.length * 2; i++) {
      const q = nextQuestion(bank, log)
      assert.ok(log.slice(-3).every((entry) => entry.id !== q.id))
      log.push(solve(q, help))
    }
    assert.equal(new Set(log.map((q) => q.id)).size, bank.length)
  }
})
