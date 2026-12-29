// Run next to a packaged bank to refresh its offline viewer after editing.
// Built-in Node modules only. Never reads a game, a profile or the network.
import { readFileSync, writeFileSync } from 'node:fs'
import { validate } from './validate.mjs'

const file = (path) => new URL(path, import.meta.url)
const read = (path) => readFileSync(file(path), 'utf8')
const bank = JSON.parse(read('bank.json'))
validate(bank, { requireBoards: true })

function hasMp3Frame(bytes) {
  // FFmpeg normally writes an ID3v2 tag before the first MPEG Layer III
  // frame. Its four size bytes each hold seven bits.
  let start = 0
  if (bytes.toString('ascii', 0, 3) === 'ID3') {
    start = 10 + bytes.subarray(6, 10).reduce((size, byte) => size * 128 + byte, 0)
  }
  if (start + 4 > bytes.length) return false
  const header = bytes.readUInt16BE(start)
  const rates = bytes[start + 2]
  return (
    (header & 0xffe6) === 0xffe2 && (header & 0x18) !== 0x08 && (rates & 0xf0) !== 0xf0 && (rates & 0x0c) !== 0x0c
  )
}

const media = {}
function include(path) {
  if (!path || media[path]) return
  const bytes = readFileSync(file(path))
  const image = path.endsWith('.webp')
  const mp3 = path.endsWith('.mp3')
  const valid = mp3
    ? hasMp3Frame(bytes)
    : bytes.toString('ascii', 0, 4) === 'RIFF' && bytes.toString('ascii', 8, 12) === (image ? 'WEBP' : 'WAVE')
  if (bytes.length < 44 || !valid) throw new Error('Bad asset ' + path)
  const type = mp3 ? 'audio/mpeg' : image ? 'image/webp' : 'audio/wav'
  media[path] = 'data:' + type + ';base64,' + bytes.toString('base64')
}

for (const topic of bank.topics) {
  for (const q of topic.items) {
    include(q.narration)
    include(q.blend)
    for (const frame of q.boards) {
      include(frame.image)
      include(frame.audio)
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
