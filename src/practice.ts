import type { Question } from './questions'
import type { Attempt } from './views'

// Rebuild from the existing log, so a saved game never needs a second progress counter.
// The caller supplies one subject and year. Other activities do not age its review queue.
export function nextQuestion(bank: Question[], log: Attempt[], topic = ''): Question {
  const available = bank.filter((q) => !topic || q.topic === topic)
  const byId = new Map(available.map((q) => [q.id, q]))
  const history = log.filter((entry) => byId.has(entry.id))
  const last = new Map<string, number>()
  const spacing = 4 // three intervening answers
  let lastReview = -spacing

  history.forEach(({ id }, index) => {
    const earlier = last.get(id)
    if (earlier !== undefined && index - earlier >= spacing && history[earlier].help !== 'solo') {
      lastReview = index
    }
    last.set(id, index)
  })

  // Stable sort preserves the authored progression within each topic.
  const seen = (q: Question) => last.get(q.id) ?? -1
  const queue = available.sort((a, b) => seen(a) - seen(b))
  const turns = history.length
  const previous = history.at(-1)
  if (previous?.help === 'retry') {
    const skill = byId.get(previous.id)!.topic
    // A close alternative after a repair, but move on if all three have just come up.
    // A neighbour that needed help last time waits for its own review. Otherwise one
    // tricky topic would fill half of the practice.
    const neighbour = queue.find((q) => {
      const index = seen(q)
      return q.topic === skill && (index === -1 || (index < turns - 3 && history[index].help === 'solo'))
    })
    if (neighbour) return neighbour
  }

  // At most one spaced review per four answers. An independent answer retires it.
  if (turns - lastReview >= spacing) {
    const due = queue.find((q) => {
      const index = seen(q)
      return index >= 0 && turns - index >= spacing && history[index].help !== 'solo'
    })
    if (due) return due
  }
  // Vary new topics after an independent answer. Avoid the same correct choice twice.
  // Then take the topic with most left, so none is stranded at the end with nothing
  // to alternate with. Array.sort is stable, so ties keep the authored order.
  if (previous?.help === 'solo') {
    const answered = byId.get(previous.id)!
    const fresh = queue.filter((q) => seen(q) === -1)
    const left = (q: Question) => fresh.filter((other) => other.topic === q.topic)
    const rank = (q: Question) =>
      left(q).length + (q.choices[q.correct] === answered.choices[answered.correct] ? 0 : 100)
    const [next] = fresh
      .filter((q) => q.topic !== answered.topic && left(q)[0] === q)
      .sort((a, b) => rank(b) - rank(a))
    if (next) return next
  }
  return queue[0]
}
