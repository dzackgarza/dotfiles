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
async function sample(force = false) {
  const start = Date.now()
  if (!force && start - last < 2000) return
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
    return media
  }
}

// Commands belong to the displayed session. Never queue or replay a button
// press across a reconnect, or pass viewer input to a shell.
let controlling = false
async function control(event) {
  if (controlling || !['play', 'pause', 'previous', 'next', 'seek'].includes(event.action)) return
  if (!Number.isFinite(event.ts) || Math.abs(Date.now() / 1000 - event.ts) > 28) return
  controlling = true
  try {
    const current = await sample(true)
    if (!current?.available || !current.package ||
        current.package !== event.player || current.title !== event.title) return
    const request = {nonce: Date.now(), player: current.package, title: current.title, action: event.action}
    if (event.action === 'seek') {
      if (!current.canSeek || !Number.isFinite(event.seconds) || !(current.duration > 0)) return
      request.seconds = Math.max(0, Math.min(event.seconds, current.duration))
    }
    const child = Bun.spawn([
      '/usr/local/bin/owl-send', 'caelestia-media.owl', 'set', 'control', JSON.stringify(request)
    ], {env: {...process.env, HOME: '/root'}, stdout: 'ignore'})
    if (await child.exited !== 0) throw Error('Launcher rejected media control')
    await Bun.sleep(500)
    await sample(true)
  } finally {
    controlling = false
  }
}

let alive = false
socket.onopen = () => { alive = true }
socket.onmessage = ({data}) => {
  const event = JSON.parse(data)
  if (event.id === 'sample' && !controlling) sample().catch(() => console.warn('Media sample unavailable'))
  if (event.id === 'media') control(event).catch(() => console.warn('Media control unavailable'))
}
socket.addEventListener('pong', () => { alive = true })
socket.onerror = socket.onclose = () => setTimeout(() => process.exit(1), 5000)
setInterval(() => {
  if (!alive) process.exit(1)
  alive = false
  socket.ping()
}, 30000)
