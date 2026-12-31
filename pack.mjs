// Bundle a second copy for families to open by double-clicking, even offline.
import { readFileSync as read, readdirSync, writeFileSync } from 'node:fs'
let html = read('dist/index.html', 'utf8')
  .replace(
    /<link rel="stylesheet"[^>]+href="([^"]+)"[^>]*>/g,
    (_, url) => '<style>' + read('dist/' + url, 'utf8') + '</style>',
  )
  .replace(
    /<script type="module"[^>]+src="([^"]+)"[^>]*><\/script>/g,
    (_, url) =>
      '<script type="module">' + read('dist/' + url, 'utf8').replace(/<\/script/gi, '<\\/script') + '</script>',
  )
// Replace paths in one pass so each new recording does not re-scan the
// growing document or copy all the recordings already embedded.
html = html.replace(/\.\.?\/((?:art|audio)\/[\w-]+\.(?:webp|mp3))/g, (_, path) => {
  const type = path.endsWith('.webp') ? 'image/webp' : 'audio/mpeg'
  return 'data:' + type + ';base64,' + read('dist/' + path).toString('base64')
})
// A change in Vite's tags would leave these files outside the portable copy.
const missed = readdirSync('dist/assets').filter((name) => html.includes(name))
if (missed.length) throw new Error('Skybolt.html still needs ' + missed.join(', '))
const licences = ['three', 'lucide', '@fontsource/nunito', '@fontsource/lilita-one']
  .map((pkg) => pkg + '\n' + read('node_modules/' + pkg + '/LICENSE', 'utf8'))
  .join('\n\n')
writeFileSync('dist/Third-party-notices.txt', licences)
const notes = '<script type="text/plain" id="third-party-notices">' + licences + '</script>'
writeFileSync(
  'dist/Skybolt.html',
  html.replace('</body>', () => notes + '</body>'),
)
