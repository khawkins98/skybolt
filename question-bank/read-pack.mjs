// Node helper for a complete portable pack. No Skybolt or Godot dependencies.
import { existsSync, readFileSync } from 'node:fs'
import { validate } from './validate.mjs'

export function readPack(file = new URL('./bank.json', import.meta.url)) {
  const read = (url) => JSON.parse(readFileSync(url, 'utf8'))
  const bank = read(file)
  validate(bank, { requireBoards: true })

  // Earlier packs and newly authored items may have no recorded wording.
  const manifest = new URL('questions/manifest.json', file)
  if (existsSync(manifest)) {
    const prompts = read(manifest)
    if (!prompts || typeof prompts !== 'object' || Array.isArray(prompts))
      throw new Error('Expected question IDs and prompt text in questions/manifest.json')
    for (const { items } of bank.topics) {
      for (const q of items) {
        if (q.narration && Object.hasOwn(prompts, q.id) && prompts[q.id] !== q.prompt)
          throw new Error(
            q.id +
              ' has stale narration. Remove narration or replace the recording and update questions/manifest.json.',
          )
      }
    }
  }
  return bank
}
