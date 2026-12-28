// Run under Oma's s6 supervisor. No home-screen placement is needed.
import {readFileSync, statSync, writeFileSync} from 'node:fs'

const [, room, device] = readFileSync('/root/.envrc', 'utf8')
  .match(/^export CAELESTIA_MEDIA_DEVICE=([a-f0-9]{64})\.([a-f0-9]{64})$/m)
const socket = new WebSocket('wss://nw-rack.dzackgarza.com/' + room + '/wire', {
  headers: {Authorization: 'Bearer ' + device},
})
const check = '/root/.config/omalauncher/widgets/.check/caelestia-media.owl'
const session = '/run/user/0/caelestia-media.json'

// The launcher suspends android.media for hidden surfaces. Its owl-check
// request runs that same source off screen. The panel writes metadata only.
let last = 0
async function sample() {
  const start = Date.now()
  if (start - last < 2000) return
  last = start
  const result = readFileSync(check + '.txt', 'utf8')
  const hash = result.match(/^sha256 ([a-f0-9]{64})\nresult ok/m)?.[1]
  if (!hash) throw Error('Panel unavailable')
  writeFileSync(check + '.want', hash + '\n')
  for (let i = 0; i < 20 && last === start; ++i) {
    await Bun.sleep(200)
    const ts = statSync(session, {throwIfNoEntry: false})?.mtimeMs
    if (!ts || ts <= start) continue
    const media = JSON.parse(readFileSync(session, 'utf8'))
    if (typeof media.available !== 'boolean') continue
    socket.send(JSON.stringify({media: {...media, ts: ts / 1000}}))
    return
  }
}

let alive = false
socket.onopen = () => { alive = true }
socket.onmessage = ({data}) => {
  if (JSON.parse(data).id === 'sample') sample().catch(() => console.warn('Media sample unavailable'))
}
socket.addEventListener('pong', () => { alive = true })
socket.onerror = socket.onclose = () => process.exit(1)
setInterval(() => {
  if (!alive) process.exit(1)
  alive = false
  socket.ping()
}, 30000)
