import { copyFileSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { join } from 'node:path'
import { previewWord } from '../question-bank/select.mjs'
import { validate } from '../question-bank/validate.mjs'

const [boards, output] = process.argv.slice(2)
if (!boards || !output) throw new Error('Expected the exported board directory and an empty output directory')
const read = (file) => JSON.parse(readFileSync(file, 'utf8'))
const bank = read('question-bank/bank.json')
const index = new Map(Object.entries(read(join(boards, 'index.json'))))
const pack = join(output, 'Question-bank')
validate(bank)

// The host game provides the existing models. Additional questions can
// supply their own complete board sequences without modifying either game.
const fromGame = new Set()
for (const { items } of bank.topics) {
  for (const q of items) {
    if (!index.has(q.id)) continue
    if (q.boards) throw new Error('Two model sources for ' + q.id)
    fromGame.add(q.id)
    q.boards = index.get(q.id).map(({ image, action }, i) => {
      const word = i === 0 ? q.target : q.tiles ? previewWord(q, i - 1) : undefined
      return {
        image: 'boards/' + image,
        ...(action && { action }),
        ...(word && { audio: 'words/' + word + '.wav' }),
      }
    })
  }
}
validate(bank, { requireBoards: true })
if (fromGame.size !== index.size) throw new Error('Unexpected extra board IDs')
for (const name of ['boards', 'words']) mkdirSync(join(pack, name), { recursive: true })
const copied = new Map()
for (const { items } of bank.topics) {
  for (const q of items) {
    const generated = fromGame.has(q.id)
    for (const { image, audio } of q.boards) {
      copy(generated ? join(boards, image.slice('boards/'.length)) : join('question-bank', image), image)
      if (audio) copy(join(generated ? 'godot/assets' : 'question-bank', audio), audio)
    }
  }
}
function copy(file, path) {
  if (copied.has(path) && !readFileSync(file).equals(readFileSync(copied.get(path))))
    throw new Error('Conflicting media for ' + path)
  copyFileSync(file, join(pack, path))
  copied.set(path, file)
}

writeFileSync(join(pack, 'bank.json'), JSON.stringify(bank, null, 2) + '\n')
for (const name of ['select.mjs', 'validate.mjs', 'rebuild.mjs', 'viewer.template', 'README.md']) {
  copyFileSync('question-bank/' + name, join(pack, name))
}
copyFileSync('docs/teaching-methods.md', join(pack, 'teaching-methods.md'))
execFileSync(process.execPath, [join(pack, 'rebuild.mjs'), '--standalone'], { stdio: 'inherit' })
renameSync(join(pack, 'Question-library.html'), join(output, 'Question-library.html'))
console.log('Packaged ' + bank.topics.flatMap((t) => t.items).length + ' questions.')
