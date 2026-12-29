// Run next to a packaged bank to refresh its offline viewer after editing.
// Built-in Node modules only. Never reads a game, a profile or the network.
import { readFileSync, writeFileSync } from 'node:fs'
import { validate } from './validate.mjs'

const file = (path) => new URL(path, import.meta.url)
const read = (path) => readFileSync(file(path), 'utf8')
const bank = JSON.parse(read('bank.json'))
validate(bank, { requireBoards: true })

const media = {}
for (const topic of bank.topics) {
  for (const q of topic.items) {
    for (const frame of q.boards) {
      for (const path of [frame.image, frame.audio]) {
        if (!path || media[path]) continue
        const bytes = readFileSync(file(path))
        const image = path.endsWith('.webp')
        if (
          bytes.length < 44 ||
          bytes.toString('ascii', 0, 4) !== 'RIFF' ||
          bytes.toString('ascii', 8, 12) !== (image ? 'WEBP' : 'WAVE')
        )
          throw new Error('Bad asset ' + path)
        media[path] = 'data:' + (image ? 'image/webp' : 'audio/wav') + ';base64,' + bytes.toString('base64')
      }
    }
  }
}

const template = read('viewer.template').replace('/* SELECT_FUNCTIONS */', () =>
  read('select.mjs').replace(/^export /gm, ''),
)
const html = (assets) =>
  template.replace('/* LIBRARY_DATA */', () => {
    const safe = JSON.stringify(bank).replaceAll('<', '\\u003c')
    return 'const bank=' + safe + '\nconst media=' + JSON.stringify(assets)
  })
writeFileSync(file('index.html'), html({}))
if (process.argv.includes('--standalone')) writeFileSync(file('Question-library.html'), html(media))
console.log('Verified ' + Object.keys(media).length + ' picture and audio assets.')
