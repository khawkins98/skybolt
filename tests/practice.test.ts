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

test('Auto changes topic after each independent answer, ignoring other subjects and years', () => {
  for (const subject of ['Maths', 'English', 'Science']) {
    for (const year of [3, 4]) {
      const pool = questions.filter((q) => q.year === year && q.subject === subject)
      const log = questions.filter((q) => !pool.includes(q)).map((q) => solve(q, 'retry'))
      const sequence: Question[] = []
      for (let i = 0; i < pool.length; i++) {
        const q = nextQuestion(pool, log)
        assert.notEqual(q.topic, sequence.at(-1)?.topic, `${subject} ${year} at ${i}`)
        sequence.push(q)
        log.push(solve(q))
      }
      assert.equal(new Set(sequence).size, pool.length)
      // Each topic still builds from its first example to its last.
      for (const topic of new Set(pool.map((q) => q.topic))) {
        const authored = pool.filter((q) => q.topic === topic)
        assert.deepEqual(
          sequence.filter((q) => q.topic === topic),
          authored,
        )
      }
      // The second lap repeats that order, so it stays mixed too.
      for (const q of sequence) {
        const again = nextQuestion(pool, log)
        assert.equal(again, q)
        log.push(solve(again))
      }
      assert.notEqual(sequence[0].topic, sequence.at(-1)!.topic)
    }
  }
})

test('leaving a chosen topic resumes Auto with a topic not tried yet', () => {
  const log = [solve(bank[0]), solve(bank.at(-1)!)]
  const tried = [bank[0].topic, bank.at(-1)!.topic]
  assert.equal(
    nextQuestion(bank, log, ''),
    bank.find((q) => !tried.includes(q.topic)),
  )
})

test('after a miss, offer a neighbour and then revisit the challenge after three other answers', () => {
  const log = [solve(bank[9], 'retry')]
  assert.equal(nextQuestion(bank, log), bank[10])
  log.push(solve(bank[10]))
  for (let i = 0; i < 2; i++) {
    const q = nextQuestion(bank, log)
    assert.notEqual(q.topic, bank.find((item) => item.id === log.at(-1)!.id)!.topic)
    log.push(solve(q))
  }
  assert.equal(nextQuestion(bank, log), bank[9])
  log.push(solve(bank[9]))
  // An independent answer removes the priority to review that item.
  const answered = new Set(log.map((entry) => entry.id))
  while (answered.size < bank.length) {
    const q = nextQuestion(bank, log)
    assert.ok(!answered.has(q.id), q.id + ' came back early')
    answered.add(q.id)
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

test('a topic that stays tricky returns once in four answers, leaving room for the rest', () => {
  // Needing a hint one time and a retry the next must not let extra reviews in.
  for (const support of [['retry'], ['hint', 'retry']] as const) {
    for (const subject of ['Maths', 'English', 'Science']) {
      for (const year of [3, 4]) {
        const pool = questions.filter((q) => q.year === year && q.subject === subject)
        const tricky = pool[0].topic
        const log: Attempt[] = []
        const topics: string[] = []
        let tries = 0
        for (let i = 0; i < 48; i++) {
          const q = nextQuestion(pool, log)
          topics.push(q.topic)
          log.push(solve(q, q.topic === tricky ? support[tries++ % support.length] : 'solo'))
        }
        assert.deepEqual(topics.slice(0, 3), [tricky, tricky, tricky])
        for (let i = 3; i + 4 <= topics.length; i++) {
          assert.ok(topics.slice(i, i + 4).filter((t) => t === tricky).length <= 1, `${subject} ${year} from ${i}`)
        }
        assert.ok(topics.slice(3).filter((t) => t === tricky).length >= 9, 'The topic still comes back')
        assert.equal(new Set(log.map((entry) => entry.id)).size, pool.length)
      }
    }
  }
})
