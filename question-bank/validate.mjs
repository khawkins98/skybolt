import { previewWord } from './select.mjs'

function check(condition, message) {
  if (!condition) throw new Error(message)
}

function text(value) {
  return typeof value === 'string' && value.trim().length > 0 && value.trim() === value
}

export function validate(bank, { requireBoards = false } = {}) {
  check(bank.version === 1 && text(bank.locale) && Array.isArray(bank.topics), 'Invalid bank header')
  const ids = new Set()
  function register(id) {
    check(text(id) && /^[a-z0-9][a-z0-9-]*$/.test(id) && !ids.has(id), 'Invalid or duplicate ID ' + id)
    ids.add(id)
  }
  for (const topic of bank.topics) {
    register(topic.id)
    const { id, name, subject, skill, goal, next, year, bonus, items } = topic
    check([name, subject, skill, goal, next].every(text), id + ' is missing teaching guidance')
    check(
      Number.isInteger(year) && year > 0 && (bonus === undefined || typeof bonus === 'boolean'),
      id + ' year or bonus',
    )
    check(Array.isArray(items) && items.length > 0, id + ' needs questions')
    for (const q of items) {
      register(q.id)
      check([1, 2, 3].includes(q.level), q.id + ' level')
      check([q.prompt, q.hint, q.example, q.why].every(text), q.id + ' prompt or support')
      check(
        Array.isArray(q.choices) &&
          q.choices.length === 3 &&
          q.choices.every(text) &&
          new Set(q.choices).size === 3,
        q.id + ' needs three distinct choices',
      )
      check([0, 1, 2].includes(q.correct), q.id + ' answer key')
      if (q.narration !== undefined) check(q.narration === 'questions/' + q.id + '.mp3', q.id + ' narration')
      if (q.blend !== undefined)
        check(q.tiles && /^[a-z]+$/.test(q.target) && q.blend === 'blends/' + q.target + '.mp3', q.id + ' blend')
      if (q.tiles !== undefined) {
        check(
          Array.isArray(q.tiles) && q.tiles.every(text) && q.tiles.filter((t) => t === '_').length === 1,
          q.id + ' gap',
        )
        check(previewWord(q, q.correct) === q.target, q.id + ' tile spelling')
      } else if (q.target !== undefined) {
        check(q.target === q.choices[q.correct], q.id + ' spoken target')
      }
      if (requireBoards || q.boards !== undefined) {
        check(
          Array.isArray(q.boards) && (q.tiles ? q.boards.length === 4 : q.boards.length >= 2),
          q.id + ' boards',
        )
        q.boards.forEach((frame, i) => {
          check(frame.image === 'boards/' + q.id + '-' + i + '.webp', q.id + ' image')
          // A tile choice alone selects its preview. A separate advance button
          // could change the visible word without changing the learner's choice.
          if (q.tiles) check(frame.action === undefined, q.id + ' tile frames cannot have an action')
          else check(text(frame.action), q.id + ' action')
          const word = i === 0 ? q.target : q.tiles ? previewWord(q, i - 1) : undefined
          if (word) check(/^[a-z]+$/.test(word), q.id + ' word filename')
          check(frame.audio === (word ? 'words/' + word + '.wav' : undefined), q.id + ' audio')
        })
      }
    }
  }
}
