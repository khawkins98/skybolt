// Pure functions for an offline host. No imports, engine, learner profile or network.
export function select(bank, { subject, year, skill, topicId, maxLevel = 3, includeBonus = false } = {}) {
  if (bank.version !== 1) throw new Error('Unsupported question bank version')
  if (![1, 2, 3].includes(maxLevel)) throw new RangeError('Choose a maximum level from 1 to 3')
  const topics = []
  for (const topic of bank.topics) {
    if (topic.bonus && !includeBonus) continue
    if (subject !== undefined && topic.subject !== subject) continue
    if (year !== undefined && topic.year !== year) continue
    if (skill !== undefined && topic.skill !== skill) continue
    if (topicId !== undefined && topic.id !== topicId) continue
    const items = topic.items.filter((q) => q.level <= maxLevel)
    if (items.length) topics.push({ ...topic, items })
  }
  return { version: bank.version, locale: bank.locale, topics }
}

export function previewWord(item, choiceIndex) {
  if (!item.tiles || !Number.isInteger(choiceIndex) || !item.choices[choiceIndex])
    throw new RangeError('Expected an available sound tile')
  return item.tiles.join('').replace('_', item.choices[choiceIndex])
}

// Paths are relative to the exported bank. The target and the correct tile
// preview can refer to the same WAV, so deduplicate across a whole selection.
export function mediaPaths(item) {
  return [item.narration, item.blend, ...item.boards.flatMap((f) => [f.image, f.audio])].filter(Boolean)
}
