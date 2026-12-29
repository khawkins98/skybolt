import bank from '../question-bank/bank.json' with { type: 'json' }

export type Subject = 'Maths' | 'English' | 'Science'

export interface Question {
  id: string
  subject: Subject
  year: 3 | 4
  topic: string
  prompt: string
  choices: [string, string, string]
  correct: number
  hint: string
  why: string
  example: string
  // Spelling targets are spoken as whole words. Keep the written alternatives silent.
  target?: string
  tiles?: string[]
  bonus?: boolean
}

// This release has a hand-drawn model for exactly three items in each topic.
// Opt into new items here once the game has a matching model and controls.
// Other games can select any subset of the bank without changing this list.
const shared = [
  'm3-groups', 'm3-place', 'm3-steps', 'm3-change', 'm3-tables', 'm3-shares', 'm3-clock', 'm3-coins', 'm3-turns', 'm3-scale',
  'm4-place', 'm4-round', 'm4-tables', 'm4-calcs', 'm4-fractions', 'm4-decimals', 'm4-measure', 'm4-shape', 'm4-grid', 'm4-time',
  'e3-find', 'e3-order', 'e3-article', 'e3-prefix', 'e3-sounds', 'e3-where', 'e3-links', 'e3-meaning', 'e3-voice', 'e3-feel',
  'e4-refer', 'e4-suffix', 'e4-spell', 'e4-possess', 'e4-comma', 'e4-speech', 'e4-tense', 'e4-head', 'e4-context', 'e4-infer',
  's3-plants', 's3-flowers', 's3-bones', 's3-food', 's3-rocks', 's3-past', 's3-light', 's3-shade', 's3-magnets', 's3-fair',
  's4-sort', 's4-homes', 's4-teeth', 's4-chain', 's4-states', 's4-water', 's4-sound', 's4-pitch', 's4-circuits', 's4-conduct',
]
const desktop = ['e3-tile', 'e4-tile', 'm3-array', 'm3-half', 'm4-link', 'm4-percent']

function release(topicIds: string[], desktopOnly: boolean): Question[] {
  return topicIds.flatMap((key) => {
    const group = bank.topics.find((t) => t.id === key)
    if (!group || ![3, 4].includes(group.year) || !['Maths', 'English', 'Science'].includes(group.subject))
      throw new Error('Unsupported Skybolt topic ' + key)
    const topic = group.name
    const year = group.year as Question['year']
    const subject = group.subject as Subject
    return [1, 2, 3].map((n) => {
      const id = key + '-' + n
      const item = group.items.find((q) => q.id === id)
      if (!item || item.choices.length !== 3) throw new Error('Expected three choices for ' + id)
      const choices = item.choices as Question['choices']
      const { prompt, correct, hint, example, why } = item
      const question: Question = { id, subject, year, topic, example, prompt, choices, correct, hint, why }
      if ('tiles' in item && Array.isArray(item.tiles)) question.tiles = item.tiles
      if ('target' in item && typeof item.target === 'string') question.target = item.target
      if ('bonus' in group && group.bonus) question.bonus = true
      if (!desktopOnly && (question.tiles || question.bonus))
        throw new Error('The browser game cannot present tile or bonus activities: ' + id)
      return question
    })
  })
}

export const questions = release(shared, false)
export const desktopActivities = release(desktop, true)
