import { existsSync, readFileSync } from 'node:fs'
import { defineConfig } from 'vite'
import { questions } from './src/questions.ts'

function readIndex(path: string): Record<string, string> {
  return existsSync(path) ? JSON.parse(readFileSync(path, 'utf8')) : {}
}

export default defineConfig(({ command }) => {
  // Share the desktop recordings. Serve them on demand in development and
  // put only this edition's matching prompts alongside the announcer at build.
  const source = 'godot/assets/questions'
  const recorded = readIndex(source + '/manifest.json')
  const clips = questions.filter((q) => recorded[q.id] === q.prompt && existsSync(source + '/' + q.id + '.mp3'))
  const dir = command === 'serve' ? source : 'audio'
  const narration = Object.fromEntries(
    clips.map(({ id, prompt }) => [id, { prompt, url: './' + dir + '/' + id + '.mp3' }]),
  )
  const folder = 'godot/narration/'
  const index = readIndex(folder + 'index.json')
  const lines = new Set([
    'Choice 1.',
    'Choice 2.',
    'Choice 3.',
    ...questions.flatMap((q) => [q.hint, q.example, ...(q.target ? [] : q.choices)]),
  ])
  const extras: Record<string, string> = {}
  const files = new Set<string>()
  for (const text of lines) {
    const name = index[text]
    if (!name || !/^[\w-]+\.mp3$/.test(name) || !existsSync(folder + name)) continue
    files.add(name)
    extras[text] = './' + (command === 'serve' ? folder : 'audio/narration-') + name
  }
  return {
    base: './',
    build: { assetsInlineLimit: 100000, chunkSizeWarningLimit: 1300 },
    define: {
      'import.meta.env.QUESTION_NARRATION': JSON.stringify(narration),
      'import.meta.env.LESSON_NARRATION': JSON.stringify(extras),
    },
    plugins: [
      {
        name: 'question-narration',
        apply: 'build',
        generateBundle() {
          for (const name of files) {
            this.emitFile({
              type: 'asset',
              fileName: 'audio/narration-' + name,
              source: readFileSync(folder + name),
            })
          }
          for (const { id } of clips) {
            const name = id + '.mp3'
            this.emitFile({ type: 'asset', fileName: 'audio/' + name, source: readFileSync(source + '/' + name) })
          }
        },
      },
    ],
  }
})
