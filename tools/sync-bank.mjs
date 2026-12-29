import { readFileSync, writeFileSync } from 'node:fs'
import { questions, desktopActivities } from '../src/questions.ts'
import { validate } from '../question-bank/validate.mjs'

const source = JSON.parse(readFileSync('question-bank/bank.json', 'utf8'))
validate(source)
for (const [file, items, indent] of [
  ['bank', questions, 0],
  ['visuals', desktopActivities, 2],
]) {
  const path = 'godot/assets/' + file + '.json'
  const output = JSON.stringify(items, null, indent) + '\n'
  if (process.argv.includes('--check')) {
    if (readFileSync(path, 'utf8') !== output) throw new Error(path + ' is stale. Run npm run bank:sync')
  } else {
    writeFileSync(path, output)
  }
}
console.log('Verified the bank and both Skybolt editions.')
