import { test } from 'node:test'
import assert from 'node:assert/strict'
import { questions } from '../src/questions.ts'

test('progress IDs and questions are unique, complete and concise', () => {
  assert.equal(new Set(questions.map((q) => q.id)).size, questions.length)
  assert.equal(new Set(questions.map((q) => q.prompt)).size, questions.length)
  for (const q of questions) {
    assert.match(q.id, /^[mes][34]-[a-z]+-\d+$/)
    assert.equal(q.id.slice(0, 2), q.subject[0].toLowerCase() + q.year)
    assert.equal(q.choices.length, 3, q.id)
    assert.equal(new Set(q.choices).size, 3, q.id)
    assert.ok([0, 1, 2].includes(q.correct), q.id)
    for (const field of [q.topic, q.prompt, q.hint, q.why, q.example, ...q.choices]) {
      assert.ok(field.trim() && field.trim() === field && field.length <= 150, q.id)
    }
    assert.ok(
      q.choices.every((text) => text.length <= 55),
      q.id,
    )
  }
})

test('each subject and year has mixed answer positions and fresh practice per topic', () => {
  for (const subject of ['Maths', 'English', 'Science']) {
    for (const year of [3, 4]) {
      const pool = questions.filter((q) => q.subject === subject && q.year === year)
      const topics = new Set(pool.map((q) => q.topic))
      assert.ok(pool.length >= 30 && topics.size >= 10)
      for (const topic of topics) {
        const group = pool.filter((q) => q.topic === topic)
        assert.ok(group.length >= 3, topic)
        assert.ok(new Set(group.map((q) => q.correct)).size > 1, topic)
      }
      for (const position of [0, 1, 2]) {
        assert.ok(pool.filter((q) => q.correct === position).length >= pool.length / 4)
      }
    }
  }
})

test('maths keys match separate calculations, units, clock and grid readings', () => {
  const keys: Record<string, (number | string)[]> = {
    'm3-groups': [2 * 3, 3 * 3, 12 / 3],
    'm3-place': [4 * 10, 5 * 100, 6 * 100 + 9],
    'm3-steps': [28 + 4, 40 - 8, 300 - 50],
    'm3-change': [124 + 30, 185 - 40, 200 - 168],
    'm3-tables': [5 * 4, 5 * 8, 48 / 8],
    'm3-shares': [14 / 2, 16 / 4, (3 * 16) / 4],
    'm3-clock': ['10:15 am', 45 - 20 + ' minutes', 60 + 15 - 50 + ' minutes'],
    'm3-coins': [50 - 30, 100 - 72, 100 - 45 - 20].map((n) => n + 'p'),
    'm3-turns': [4 / 4, 4 / 2, 'One quarter'],
    'm3-scale': [2 * 4, 15 / 5, (6 - 4) * 5],
    'm4-place': [4 * 1000, 3057 + 1000, Math.max(6085, 6508, 6580)],
    'm4-round': [48, 350, 2436].map((n, i) => {
      const unit = 10 ** (i + 1)
      return Math.round(n / unit) * unit
    }),
    'm4-tables': [6 * 7, 9 * 7, 96 / 12],
    'm4-calcs': [1250 + 320, 2000 - 650, 1375 + 465],
    'm4-fractions': [8 / 2, (8 * 3) / 4, 'One half'],
    'm4-decimals': [(6 / 10).toFixed(2), Math.max(0.75, 0.08, 0.8) + ' m', '£' + 3 / 4],
    'm4-measure': [2 * 100 + 30 + ' cm', '3,000 m', 1650 - 1000 + ' m'],
    'm4-shape': [4 * 3, 2 * (4 + 3) + ' m', 28 / 4 + ' m'],
    'm4-grid': ['(3, 4)', '(6, 3)', '2 left, 1 up'],
    'm4-time': ['4:30 pm', '17:45', (15 - 13) * 60 + 10 - 45 + ' minutes'],
  }
  const maths = questions.filter((q) => q.subject === 'Maths')
  assert.equal(Object.values(keys).flat().length, maths.length)
  for (const q of maths) {
    const [group, index] = [q.id.slice(0, q.id.lastIndexOf('-')), Number(q.id.split('-').at(-1))]
    const expected = keys[group][index - 1]
    assert.equal(q.choices[q.correct], expected.toLocaleString('en-GB'), q.id)
  }
})
