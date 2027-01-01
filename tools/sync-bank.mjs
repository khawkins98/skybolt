import { existsSync, readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs'
import { questions, desktopActivities } from '../src/questions.ts'
import { previewWord } from '../question-bank/select.mjs'
import { validate } from '../question-bank/validate.mjs'

const source = JSON.parse(readFileSync('question-bank/bank.json', 'utf8'))
validate(source)
const check = process.argv.includes('--check')
const assets = 'godot/assets/'
const stale = []

// Lesson JSON, shared artwork and game calls are mirrors. Never generate or
// overwrite the classroom recordings, which are authored directly in Godot.
function sync(name, bytes) {
  const path = assets + name
  if (existsSync(path) && bytes.equals(readFileSync(path))) return
  if (check) stale.push(path)
  else writeFileSync(path, bytes)
}

for (const [file, items, indent] of [
  ['bank', questions, 0],
  ['visuals', desktopActivities, 2],
]) {
  sync(file + '.json', Buffer.from(JSON.stringify(items, null, indent) + '\n'))
}
for (const [dir, suffix, destination] of [
  ['public/art/', '.webp', ''],
  ['public/audio/', '.mp3', 'audio/'],
]) {
  const files = readdirSync(dir).filter((file) => file.endsWith(suffix))
  for (const name of files) sync(destination + name, readFileSync(dir + name))
  // An old mirror can hide a deleted source. Do not silently remove artwork or audio.
  for (const name of readdirSync(assets + destination)) {
    if (name.endsWith(suffix) && !files.includes(name))
      throw new Error('Review ' + assets + destination + name + ' with no source at ' + dir + name)
  }
}
if (stale.length) throw new Error('Run npm run bank:sync to refresh ' + stale.join(', '))

// Work in progress can still be previewed and exported to the portable viewer.
// A desktop release promises a complete, matching offline recording set.
if (process.argv.includes('--release')) {
  const manifest = JSON.parse(readFileSync(assets + 'questions/manifest.json', 'utf8'))
  const issues = []
  function requireClip(path) {
    const file = statSync(assets + path, { throwIfNoEntry: false })
    if (!file?.isFile() || !file.size) issues.push('Missing or empty ' + path)
  }
  for (const q of [...questions, ...desktopActivities]) {
    if (manifest[q.id] !== q.prompt) issues.push('Missing or stale recording text for ' + q.id)
    requireClip('questions/' + q.id + '.mp3')
    if (q.target) requireClip('words/' + q.target + '.wav')
    if (!q.tiles) continue
    requireClip('blends/' + q.target + '.mp3')
    for (const i of q.choices.keys()) requireClip('words/' + previewWord(q, i) + '.wav')
  }
  if (issues.length) throw new Error([...new Set(issues)].join('\n'))
  console.log('Checked release prompts, spelling previews and sound-out cues.')
}
console.log((check ? 'Verified' : 'Synced') + ' lesson JSON, shared art and game audio.')

// Supplemental narration can fall back to system speech as lessons change.
// Count distinct display strings, including the classic reader's slot labels.
const narration = 'godot/narration/'
const index = narration + 'index.json'
const clips = existsSync(index) ? JSON.parse(readFileSync(index, 'utf8')) : {}
const files = new Set(Object.values(clips))
for (const name of files) {
  const file = statSync(narration + name, { throwIfNoEntry: false })
  if (!file?.isFile() || !file.size) throw new Error('Missing or empty narration clip ' + name)
}
const lines = {
  hints: new Set(),
  examples: new Set(),
  answers: new Set(),
  labels: new Set(['Choice 1.', 'Choice 2.', 'Choice 3.']),
}
for (const q of [...questions, ...desktopActivities]) {
  lines.hints.add(q.hint)
  lines.examples.add(q.example)
  if (!q.target) for (const answer of q.choices) lines.answers.add(answer)
}
for (const [kind, texts] of Object.entries(lines)) {
  const missing = [...texts].filter((text) => !Object.hasOwn(clips, text))
  console.log(`Narration fallback for ${kind}: ${missing.length} of ${texts.size} missing.`)
  if (check) for (const text of missing) console.log('  ' + text)
}
