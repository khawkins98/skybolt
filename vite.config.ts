import { existsSync, readFileSync } from 'node:fs'
import { defineConfig } from 'vite'
import { questions } from './src/questions.ts'

export default defineConfig(({ command }) => {
  // Share the desktop recordings. Serve them on demand in development and
  // put only this edition's matching prompts alongside the announcer at build.
  const source = 'godot/assets/questions'
  const manifest = source + '/manifest.json'
  const recorded: Record<string, string> = existsSync(manifest) ? JSON.parse(readFileSync(manifest, 'utf8')) : {}
  const clips = questions.filter((q) => recorded[q.id] === q.prompt && existsSync(source + '/' + q.id + '.mp3'))
  const dir = command === 'serve' ? source : 'audio'
  const narration = Object.fromEntries(
    clips.map(({ id, prompt }) => [id, { prompt, url: './' + dir + '/' + id + '.mp3' }]),
  )
  return {
    base: './',
    build: { assetsInlineLimit: 100000, chunkSizeWarningLimit: 1300 },
    define: { 'import.meta.env.QUESTION_NARRATION': JSON.stringify(narration) },
    plugins: [
      {
        name: 'question-narration',
        apply: 'build',
        generateBundle() {
          for (const { id } of clips) {
            const name = id + '.mp3'
            this.emitFile({ type: 'asset', fileName: 'audio/' + name, source: readFileSync(source + '/' + name) })
          }
        },
      },
    ],
  }
})
