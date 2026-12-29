// Bundle a second copy for families to open by double-clicking, even offline.
import { readFileSync as read, writeFileSync, readdirSync } from 'node:fs'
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
for (const dir of ['art', 'audio']) {
  for (const name of readdirSync('dist/' + dir)) {
    const path = dir + '/' + name
    const type = name.endsWith('.webp') ? 'image/webp' : 'audio/mpeg'
    html = html
      .replaceAll('../' + path, './' + path)
      .replaceAll('./' + path, 'data:' + type + ';base64,' + read('dist/' + path).toString('base64'))
  }
}
const licences = ['three', 'lucide', '@fontsource/nunito', '@fontsource/lilita-one']
  .map((pkg) => pkg + '\n' + read('node_modules/' + pkg + '/LICENSE', 'utf8'))
  .join('\n\n')
writeFileSync('dist/Third-party-notices.txt', licences)
const notes = '<script type="text/plain" id="third-party-notices">' + licences + '</script>'
writeFileSync(
  'dist/Skybolt.html',
  html.replace('</body>', () => notes + '</body>'),
)
