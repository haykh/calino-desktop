import { readFileSync, writeFileSync } from 'node:fs'
const file = new URL('../upstream/dist/index.html', import.meta.url)
const html = readFileSync(file, 'utf8')
const patched = html.replace('connect-src ', 'connect-src ipc: http://ipc.localhost ')
if (patched === html) {
  console.error('patch-csp: no connect-src found in upstream/dist/index.html (upstream CSP changed?)')
  process.exit(1)
}
writeFileSync(file, patched)
