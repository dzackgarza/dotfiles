import assert from "node:assert/strict"
import { mkdtempSync, rmSync } from "node:fs"
import { tmpdir } from "node:os"
import { isAbsolute, join } from "node:path"
import { afterAll } from "vitest"

const inherited = {
  XDG_RUNTIME_DIR: process.env.XDG_RUNTIME_DIR,
  WAYLAND_DISPLAY: process.env.WAYLAND_DISPLAY,
  PULSE_SERVER: process.env.PULSE_SERVER,
  PIPEWIRE_RUNTIME_DIR: process.env.PIPEWIRE_RUNTIME_DIR,
}
const runtime = mkdtempSync(join(tmpdir(), "ags-test-"))

process.env.XDG_RUNTIME_DIR = runtime
if (inherited.WAYLAND_DISPLAY !== undefined && !isAbsolute(inherited.WAYLAND_DISPLAY)) {
  assert(inherited.XDG_RUNTIME_DIR !== undefined)
  process.env.WAYLAND_DISPLAY = join(inherited.XDG_RUNTIME_DIR, inherited.WAYLAND_DISPLAY)
}
if (inherited.XDG_RUNTIME_DIR !== undefined) {
  process.env.PULSE_SERVER = inherited.PULSE_SERVER ?? `unix:${inherited.XDG_RUNTIME_DIR}/pulse/native`
  process.env.PIPEWIRE_RUNTIME_DIR = inherited.PIPEWIRE_RUNTIME_DIR ?? inherited.XDG_RUNTIME_DIR
}

afterAll(() => {
  rmSync(runtime, { recursive: true })
  for (const [name, value] of Object.entries(inherited)) {
    if (value === undefined) delete process.env[name]
    else process.env[name] = value
  }
})
