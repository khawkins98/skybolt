import { copyFileSync, existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { join } from 'node:path'
import { mediaPaths, previewWord } from '../question-bank/select.mjs'
import { validate } from '../question-bank/validate.mjs'

const [boards, output] = process.argv.slice(2)
if (!boards || !output) throw new Error('Expected the exported board directory and an empty output directory')
const read = (file) => JSON.parse(readFileSync(file, 'utf8'))
const bank = read('question-bank/bank.json')
const index = new Map(Object.entries(read(join(boards, 'index.json'))))
const pack = join(output, 'Question-bank')
const manifestPath = 'godot/assets/questions/manifest.json'
const prompts = existsSync(manifestPath) ? read(manifestPath) : {}
validate(bank)

// The host game provides the existing models. Additional questions can
// supply their own complete board sequences without modifying either game.
const fromGame = new Set()
for (const { items } of bank.topics) {
  for (const q of items) {
    if (!index.has(q.id)) continue
    if (q.boards) throw new Error('Two model sources for ' + q.id)
    fromGame.add(q.id)
    // Keep recordings tied to the exact prompt they were made for. A changed
    // question is still usable while its new recording is being prepared.
    const narration = 'questions/' + q.id + '.mp3'
    const blend = 'blends/' + q.target + '.mp3'
    const recorded = existsSync(join('godot/assets', narration))
    if (q.narration || q.blend) throw new Error('Use the game audio directory for ' + q.id)
    if (recorded && prompts[q.id] === q.prompt) q.narration = narration
    else if (recorded || Object.hasOwn(prompts, q.id))
      console.warn('Omitting stale or missing narration for ' + q.id)
    if (q.tiles && existsSync(join('godot/assets', blend))) q.blend = blend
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
for (const name of ['boards', 'words', 'questions', 'blends']) mkdirSync(join(pack, name), { recursive: true })
const copied = new Map()
const recordedPrompts = {}
for (const { items } of bank.topics) {
  for (const q of items) {
    const generated = fromGame.has(q.id)
    const assets = generated ? 'godot/assets' : 'question-bank'
    if (q.narration) recordedPrompts[q.id] = generated ? prompts[q.id] : q.prompt
    for (const path of mediaPaths(q)) {
      const board = generated && path.startsWith('boards/')
      copy(board ? join(boards, path.slice('boards/'.length)) : join(assets, path), path)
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
writeFileSync(join(pack, 'questions/manifest.json'), JSON.stringify(recordedPrompts, null, 2) + '\n')
for (const name of [
  'select.mjs',
  'validate.mjs',
  'read-pack.mjs',
  'practice.mjs',
  'rebuild.mjs',
  'viewer.template',
  'README.md',
]) {
  copyFileSync('question-bank/' + name, join(pack, name))
}
mkdirSync(join(pack, 'playtests'), { recursive: true })
for (const name of [
  'teaching-methods.md',
  'learning-game-workflow.md',
  'playtests/listen-before.jpg',
  'playtests/read-together.jpg',
]) {
  copyFileSync(join('docs', name), join(pack, name))
}
execFileSync(process.execPath, [join(pack, 'rebuild.mjs'), '--standalone'], { stdio: 'inherit' })
renameSync(join(pack, 'Question-library.html'), join(output, 'Question-library.html'))
console.log('Packaged ' + bank.topics.flatMap((t) => t.items).length + ' questions.')
