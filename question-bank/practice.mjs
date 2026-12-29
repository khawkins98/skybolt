// Example host. Run with Node from the extracted ZIP, even from a different cwd.
import { statSync } from 'node:fs'
import { readPack } from './read-pack.mjs'
import { mediaPaths, previewWord, select } from './select.mjs'

const file = new URL('./bank.json', import.meta.url)
const bank = readPack(file)
const topics = [
  ...select(bank, { year: 4, skill: 'fractions.equivalence', maxLevel: 2 }).topics,
  ...select(bank, { year: 3, skill: 'spelling.sound-mapping' }).topics,
]
const items = topics.flatMap((t) => t.items)
const files = new Set(items.flatMap(mediaPaths))
for (const path of files) {
  const asset = statSync(new URL(path, file))
  if (!asset.isFile() || !asset.size) throw new Error('Missing media file ' + path)
}
console.log(items.length + ' questions, ' + files.size + ' media files')

// Simulate choosing the first visible option after a repeatable shuffle.
for (const q of items) {
  const order = [2, 0, 1]
  console.log(q.id, q.prompt, q.boards[0].image, q.narration ?? '')
  console.log(order.map((i) => q.choices[i]).join(' | '))
  const picked = order[0]
  if (q.tiles) {
    const preview = q.boards[1 + picked]
    console.log('Preview', previewWord(q, picked), preview.image, preview.audio)
    // A real host waits here for Check word and allows another preview.
  }
  console.log(picked === q.correct ? q.why : q.hint)
}
