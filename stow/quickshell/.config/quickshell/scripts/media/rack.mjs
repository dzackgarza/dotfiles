// Coordinator's NW relay handles both authenticated ends of this room.
export const feeds = {
  media: {kind: 'android.media'},
  recent: {
    kind: 'cmd',
    path: 'python3 -B ~/coordinator/apps/nw/caelestia-media/history.py',
    every: 60,
    json: true,
  },
}
