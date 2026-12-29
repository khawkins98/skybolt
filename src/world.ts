import * as T from 'three'
import { makeStage, type Stage } from './world/stage.ts'
import { makeSky } from './world/sky.ts'
import { blue, jade, props, red } from './world/props.ts'

const grasses = [0x80ce2c, 0x7ac92a, 0x83cc30, 0x92d234, 0x73c92c]
const cobbles = [0xffd692, 0xf2bc76, 0xffc97e, 0xf7c37a, 0xf2c283]
const planks = [0xd68b49, 0xdf934a, 0xf6a659, 0xf2a355, 0xf9aa5c]
const rock = [0x485981, 0x6a7797, 0x7889ad, 0x526286]
const dark = 0x344570
const sides = [-1, 1]

function terrain(stage: Stage) {
  const { box, pick, rand } = stage

  // Exposed rock tapers in steps under the grassy cap.
  function island(x: number, y: number, z: number, w: number, d: number, far = false) {
    const layer = far ? 'distant' : 'terrain'
    const s = Math.min(w, d) * 0.43
    box(x, y - 0.64, z, w, 0.64, d, pick(grasses), layer)
    box(x, y - 1.42, z, w - 0.08, 0.89, d - 0.08, 0xa35b36, layer)
    box(x, y - s * 0.52 - 1, z, w - 1, s * 0.52, d - 1, pick(rock), layer)
    box(x, y - s * 0.8 - 1, z, w * 0.74, s * 0.36, d * 0.68, pick(rock), layer)
    for (let j = 0; j < (w * d) / 9; j++) {
      const px = rand() - 0.5
      const pz = rand() - 0.5
      const h = Math.pow(1 - Math.max(Math.abs(px), Math.abs(pz)), 2) * s * 2
      box(x + px * (w - 1.6), y - h - 2, z + pz * (d - 1.6), 1.65, h + 0.6, 1.65, pick(rock), layer)
    }
  }

  function grass(x: number, z: number, w: number, d: number) {
    // Loose patchwork of turf with small cut grass at the joins.
    for (let i = 0; i < w * d * 0.66; i++) {
      const px = x + (rand() - 0.5) * (w - 0.9),
        pz = z + (rand() - 0.5) * (d - 0.75)
      const width = 0.28 + rand() * 0.61
      box(px, -0.05, pz, width, 0.053 + rand() * 0.006, width * 0.68, pick(grasses), 'path')
    }
  }

  function path(x: number, z: number, w: number, d: number, palette = cobbles) {
    box(x, -0.05, z, w, 0.062, d, 0xe0a560, 'path')
    const cols = Math.max(2, Math.round(w / 1.26))
    const dx = w / cols
    for (let j = 0; j < d; j++) {
      const pz = z - d * 0.5 + j + 0.5
      for (let i = 0; i < cols; i++) {
        const px = x - w * 0.5 + (i + 0.5) * dx + (rand() - 0.5) * 0.22
        const ww = dx + (rand() - 0.42) * 0.23
        const h = 0.018 + rand() * 0.007
        box(px, -0.06, pz, ww, h + 0.06, 1.02, pick(palette), 'path')
        if (rand() < 0.34)
          box(
            px + rand() * 0.4,
            h,
            pz + (rand() - 0.5) * 0.6,
            0.1 + rand() * 0.25,
            0.004,
            0.17,
            pick(palette),
            'path',
          )
      }
      for (const f of sides)
        if (rand() > 0.21) {
          const px = x + f * (w * 0.5 + rand() * 0.5)
          box(
            px,
            -0.05,
            pz,
            rand() * 0.47 + 0.24,
            0.065 + rand() * 0.012,
            rand() * 0.6 + 0.34,
            pick(palette),
            'path',
          )
        }
    }
  }

  function bridge(x: number, z: number, w: number) {
    box(x, -0.38, z, w, 0.34, 7, 0x793d2b, 'terrain')
    for (let j = 0; j < 14; j++) {
      const pz = z + (j - 6.5) * 0.5
      box(x, -0.19, pz, w - 0.22, 0.19, 0.465, pick(planks), 'terrain')
      for (const f of sides) box(x + f * (w / 2 - 0.54), 0, pz, 0.11, 0.013, 0.11, 0x845134, 'terrain')
    }
    for (const f of sides) {
      const edge = x + f * (w / 2 - 0.16)
      const trim = z > 0 ? blue : red
      box(edge, -0.54, z, 0.33, 0.68, 7, 0x824927, 'terrain')
      box(edge, 0.14, z, 0.34, 0.09, 7, trim[0], 'terrain')
      for (const off of [-3.5, 0, 3.5]) {
        box(edge, -0.58, z + off, 0.45, 1.28, 0.45, dark)
        box(edge, 0.54, z + off, 0.49, 0.26, 0.49, 0xffba39)
        box(edge, 0.8, z + off, 0.32, 0.13, 0.32, 0xfffa94, 'lit')
      }
    }
  }

  return { island, grass, path, bridge }
}

function flagArena(stage: Stage) {
  const { box, solid, rand } = stage
  const { tree, meadow, castle, classroom, crate } = props(stage)
  const { island, grass, path, bridge } = terrain(stage)

  island(0, 0, 0, 26, 10)
  grass(0, 0, 26, 10)
  path(0, 0, 5, 10)
  for (const s of sides) {
    const paint = s > 0 ? blue : red
    island(0, 0, s * 19, 28, 14)
    grass(0, s * 19, 28, 14)
    path(0, 19 * s, 5, 14)
    path(9 * s, 17 * s, 2.4, 10)
    path(-9 * s, 17 * s, 2.4, 10)
    path(9 * s, 0, 3, 10)
    for (const z of [0, 16 * s, 20 * s]) path(5.5 * s, z, 6, 2)
    for (const z of [16 * s, 20 * s]) path(-5.5 * s, z, 6, 2)

    castle(-s, paint)
    classroom(-7 * s, 16 * s, paint)
    bridge(0, s * 8.5, 5.6)
    for (const side of sides) {
      bridge(side * 9, s * 8.5, 4)
      tree(12.12 * side, 13.43 * s, 1.14)
      tree(12.84 * side, 19.5 * s, 0.99)
      tree(11.9 * side, 22.72 * s, 0.77)
      tree(11.77 * side, 3.33 * s, 0.76)
      crate(5.1 * side, 13 * s, 2.3, 1.1, s * side > 0)
      for (let j = 0; j < 19; j++) {
        meadow(side * (10.78 + rand() * 2.9), s * (12.42 + rand() * 12), j % 3 === 0)
        meadow(side * (10.85 + rand() * 1.85), s * (0.1 + rand() * 4.4), j % 4 === 0)
      }
      for (let j = 0; j < 10; j++) {
        meadow(side * (3.46 + rand() * 3.43), s * (2.06 + rand() * 2.49), j % 3 === 0)
        meadow(side * (3.49 + rand() * 3.21), s * (13.84 + rand() * 0.85), j % 4 === 0)
      }

      // Flanking stone sentries lend scale to the centre island.
      const x = side * 5.17,
        z = s * 3.46
      solid(x, z, 1.36, 1.36, 3.34)
      box(x, 0, z, 1.48, 0.56, 1.48, 0x596a92)
      box(x, 0.56, z, 1.25, 1.78, 1.25, 0xa0afcc)
      box(x, 2.34, z, 1.51, 0.26, 1.51, 0xecf3fa)
      box(x, 2.6, z, 1.2, 0.3, 1.2, dark)
      box(x, 2.9, z, 0.86, 0.55, 0.86, paint[0])
      box(x, 3.45, z, 0.58, 0.17, 0.58, 0xffd03b)
    }
    // Colour-coded flag sockets indicate which side to return to.
    for (const [j, c] of [dark, paint[0], 0xffffff, paint[1]].entries()) {
      const d = 3.64 - j * 0.36
      box(0, 0, 20 * s, d, 0.045 + j * 0.012, d, c, 'terrain')
    }
  }

  // A low hurdle makes the shortest route a jump. The side bridges stay clear.
  solid(0, 0, 4.2, 1.05, 1.02)
  box(0, 0, 0, 4.2, 0.96, 1.05, dark)
  box(0, 0.92, 0, 4.26, 0.1, 1.1, 0xffb521)
  for (const s of sides) {
    for (const x of [-1.25, 0, 1.25]) {
      for (const f of sides) box(x + f * 0.19, 0.39, 0.55 * s, 0.2, 0.67, 0.085, 0xffdf44, 'lit', 0.78 * f)
    }
    box(s * 2.03, 0, 0, 0.2, 1.06, 1.1, 0xffb121)
  }

  return (x: number, z: number) => {
    const ax = Math.abs(x),
      az = Math.abs(z)
    if (az <= 5 && ax <= 13) return 0
    if (az >= 12 && az <= 26 && ax <= 14) return 0
    if (az < 12 && (ax <= 2.8 || Math.abs(ax - 9) <= 2)) return 0
    return null
  }
}

function race(stage: Stage) {
  const { box, pick, rand } = stage
  const { gate, classroom, meadow, tree, crate, trophy } = props(stage)
  const { path, grass, island } = terrain(stage)
  const track = [0xffca7a, 0xffd584, 0xfbc673, 0xfac673, 0xffd68b]
  for (let i = 0; i < 8; i++) {
    const z = i * -20
    const autumn = i === 3 || i === 4
    island(0, 0, z, 16, 20)
    grass(0, z, 16, 20)
    path(0, z, 10.42, 20, track)
    for (const f of sides) {
      for (let j = 0; j < 5; j++) {
        box(f * 2, 0, z + j * 4 - 9, 0.14, 0.033, 1.65, 0xffebbd, 'terrain')
        const post = z + j * 4 - 9
        if (Math.abs(post % 35) > 1 && Math.abs(post % 35) < 34) {
          box(f * 7.9, 0, post, 0.28, 0.78, 0.28, dark)
          box(f * 7.9, 0.78, post, 0.3, 0.18, 0.3, autumn ? 0xfca237 : jade[1])
        }
      }
      box(f * 7.9, 0, z, 0.17, 0.19, 20, dark)
      for (let j = 0; j < 30; j++) meadow(f * (5.95 + rand() * 1.8), z + (rand() - 0.5) * 19.92, j % 4 === 0)
      const ledge = f * 10.74
      island(ledge, -0.65, z, 5.5, 8)
      for (let j = -1; j <= 1; j++) tree(ledge + rand() * 1.4, z + j * 3, 0.7 + rand() * 0.9, autumn, -0.64, true)
    }
    if (i === 7) continue
    // Painted double chevron on the approach to each stretch.
    for (const f of sides)
      for (let j = 0; j < 2; j++)
        for (let k = 0; k < 5; k++) {
          box(f * (0.12 + k * 0.205), 0.032, z - 4.81 + j * 0.8 + k * 0.12, 0.21, 0.004, 0.36, 0xfff9cd, 'terrain')
        }
  }

  const hurdles = [
    [-13, 0],
    [-23, -4, 4],
    [-44, -4, 0],
    [-55, 4],
    [-64, 0],
    [-79, 0, 4],
    [-91, -4],
    [-99, 0],
    [-114, -4, 4],
    [-126, -4, 0],
  ] as const
  for (const [z, ...lanes] of hurdles) {
    for (const x of lanes) crate(x, z, 3.38, pick([1, 1.14, 1.28]), z % 2 === 0)
  }
  for (const z of [-35, -70, -105, -140]) gate(z, z === -140)
  classroom(-5, 1, blue)
  trophy(-147.5)
  return (x: number, z: number) => (Math.abs(x) <= 8 && z >= -150 && z <= 10 ? 0 : null)
}

function scenery(stage: Stage, racing: boolean) {
  const { box, rand, animate } = stage
  const { tree } = props(stage)
  const { island } = terrain(stage)
  const streams = new T.Group()
  animate(streams, (t) => {
    streams.position.y = -((t * 4) % 3)
  })
  for (let i = 0; i < (racing ? 34 : 24); i++) {
    const a = i * 2.399
    const radius = 30 + rand() * 32
    const x = racing ? (i % 2 === 0 ? -1 : 1) * (20 + rand() * 33) : Math.cos(a) * radius
    const z = racing ? 25 - i * 6 : Math.sin(a) * radius * 1.35
    if (!racing && Math.abs(x) < 11) continue
    const y = -8 + rand() * 18
    const w = 6 + rand() * 9
    island(x, y, z, w, 9, true)
    for (let j = -1; j < 2; j++) {
      tree(x + j * w * 0.34, z + rand() * 2 - 1, 0.8 + rand() * 0.75, i % 6 === 0, y, true)
    }
    if (i % 3 === 0) {
      const dx = x - Math.sign(x) * (w * 0.5 - 0.7)
      box(dx, y - 30, z, 2.1, 30.18, 2.6, 0x35d7fb, 'distant')
      box(dx, y, z, 4, 0.14, 2.49, 0x00b8ed, 'distant')
      box(dx, y, z, 2.5, 0.29, 2.39, 0xb3ffff, 'distant')
      for (let j = 0; j < 9; j++)
        box(dx, y - 3 - j * 3, z + Math.sin(j) * 0.62, 2.2, 1.38, 0.48, 0xadfffe, 'lit', 0, streams)
    }
  }
}

export function makeWorld(scene: T.Scene, mode: 'flag' | 'run') {
  const racing = mode === 'run'
  const stage = makeStage(scene, racing)
  const disposeSky = makeSky(scene, stage, racing)
  const floor = racing ? race(stage) : flagArena(stage)
  scenery(stage, racing)
  stage.bake()
  stage.update(0)
  return {
    floor,
    blocks: stage.blocks,
    update: stage.update,
    dispose() {
      disposeSky()
      stage.dispose()
    },
  }
}
