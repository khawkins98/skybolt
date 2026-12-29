import { test } from 'node:test'
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { cpSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

test('draft sync repairs mirrors without rewriting recordings, release checks require complete media', (t) => {
  const cwd = mkdtempSync(join(tmpdir(), 'skybolt-sync-'))
  t.after(() => rmSync(cwd, { recursive: true, force: true }))
  for (const file of [
    'package.json',
    'tools/sync-bank.mjs',
    'src/questions.ts',
    'question-bank',
    'public',
    'godot/assets',
  ])
    cpSync(file, join(cwd, file), { recursive: true })

  function run(args: string[], expected = 0) {
    const result = spawnSync(process.execPath, ['tools/sync-bank.mjs', ...args], { cwd, encoding: 'utf8' })
    assert.equal(result.status, expected, result.stderr)
    return result.stderr
  }

  const assets = join(cwd, 'godot/assets')
  const logo = join(assets, 'logo.webp')
  const manifest = join(assets, 'questions/manifest.json')
  const stale = JSON.parse(readFileSync(manifest, 'utf8'))
  stale['m4-link-1'] = 'Outdated question'
  writeFileSync(manifest, JSON.stringify(stale))
  writeFileSync(logo, 'old logo')
  assert.match(run(['--check'], 1), /logo.webp/)
  assert.equal(readFileSync(logo, 'utf8'), 'old logo')
  run([])
  assert.deepEqual(readFileSync(logo), readFileSync('public/art/logo.webp'))
  rmSync(join(assets, 'questions/e3-tile-1.mp3'))
  rmSync(join(assets, 'blends/ship.mp3'))
  rmSync(join(assets, 'words/chip.wav'))
  run(['--check'])
  const errors = run(['--check', '--release'], 1)
  for (const missing of ['m4-link-1', 'e3-tile-1.mp3', 'ship.mp3', 'chip.wav'])
    assert.ok(errors.includes(missing), missing)
  rmSync(join(cwd, 'public/audio/welcome.mp3'))
  assert.match(run(['--check'], 1), /no source at public\/audio\/welcome.mp3/)
})
