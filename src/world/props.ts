import * as T from 'three'
import type { Stage } from './stage.ts'

export const blue = [0x2053df, 0x2488ff, 0x17368e] as const
export const red = [0xf62c45, 0xff5142, 0xab183f] as const
export const jade = [0x009b9b, 0x23edbf, 0x204775] as const
type Paint = readonly [number, number, number]
const gold = 0xffb52b,
  gleam = 0xffeb73,
  dark = 0x233d67,
  white = 0xfff9df
const stone = [0xb2c6e0, 0xc0cfe6, 0xcad4eb, 0xd7ddef, 0xc8d4e4]
const leaves = [0x47b922, 0x6dcc19, 0x81d522, 0x37ad29, 0x9de022]
const autumn = [0xff8a30, 0xf84327, 0xfb5940, 0xff6824, 0xffac20]

export function props(stage: Stage) {
  const { box, solid, rand, pick, shade, animate } = stage

  function tree(x: number, z: number, scale = 1, orange = false, y = 0, far = false) {
    const layer = far ? 'distant' : 'props'
    const s = scale * (0.86 + rand() * 0.26)
    const tones = orange ? autumn : leaves
    if (!far) solid(x, z, s * 0.92, s * 0.92, 5 * s)
    box(x, y, z, 0.82 * s, s * 3.6, 0.82 * s, 0x88502e, layer)
    box(x, y, z, 1.08 * s, s * 0.48, 1.08 * s, 0x643327, layer)
    const crown = y + s * 2.7
    box(x, crown, z, 3.8 * s, 1.8 * s, 3.2 * s, orange ? 0xdf4223 : 0x299833, layer)
    box(x - 0.2 * s, crown + 0.9 * s, z + 0.15 * s, 3.2 * s, 1.7 * s, 3.5 * s, pick(tones), layer)
    box(x + 0.22 * s, crown + 1.6 * s, z, 2.4 * s, 1.9 * s, 2.5 * s, tones[4]!, layer)
    for (let i = 0; i < 6; i++) {
      const a = (i * Math.PI) / 3
      box(
        x + Math.cos(a) * 1.6 * s,
        crown + (rand() * 1.8 - 0.32) * s,
        z + Math.sin(a) * 1.5 * s,
        1.34 * s,
        s * 1.1,
        1.4 * s,
        pick(tones),
        layer,
      )
    }
    if (!far) {
      for (let i = 0; i < 3; i++) {
        const a = rand() * Math.PI * 2
        box(
          x + Math.cos(a) * 1.1 * s,
          y + s * 2.55,
          z + Math.sin(a) * 1.1 * s,
          s * 0.34,
          s * 0.38,
          s * 0.34,
          0xff4835,
        )
      }
    }
  }

  function meadow(x: number, z: number, flower = false) {
    const h = 0.14 + rand() * 0.22
    box(x, 0, z, 0.065, h, 0.08, 0x249329)
    for (const f of [-1, 1])
      box(x + f * 0.115, 0, z + f * 0.025, 0.09, h * 0.78, 0.09, pick(leaves), 'props', -0.48 * f)
    if (flower) {
      const c = pick([0xff3262, 0xfffffb, 0xffba24, 0xcb56ff])
      box(x, h, z, 0.22, 0.145, 0.22, c)
      box(x, h + 0.1, z, 0.13, 0.095, 0.13, gleam)
    }
  }

  function bolt(x: number, y: number, z: number, s = 1) {
    box(x - 0.09 * s, y + 0.58 * s, z, s * 0.49, s * 0.8, 0.1, gleam, 'lit', -0.46)
    box(x, y + 0.51 * s, z, s * 0.92, s * 0.28, 0.12, gleam, 'lit')
    box(x + 0.08 * s, y, z, s * 0.35, s * 0.75, 0.1, gleam, 'lit', -0.52)
  }

  function banner(x: number, y: number, z: number, paint: Paint, s = 1) {
    box(x, y - 0.38 * s, z, 0.1 * s, 2.5 * s, 0.1 * s, dark)
    box(x, y + 2.08 * s, z, 0.26 * s, 0.26 * s, 0.26 * s, gleam)
    for (let i = 0; i < 5; i++) {
      box(
        x + (0.23 + i * 0.46) * s,
        y + (0.94 + i * 0.085) * s,
        z + Math.sin(i * 1.4) * 0.14,
        0.48 * s,
        1.12 * s,
        0.21,
        paint[i === 1 || i === 4 ? 1 : 0],
      )
    }
  }

  function tower(x: number, z: number, w: number, h: number, paint: Paint, f: number, physical = true) {
    if (physical) solid(x, z, w + 0.25, w + 0.25, h + 3)
    const front = z + (f * w) / 2
    box(x, 0, z, w - 0.08, h, w - 0.08, 0x859cc2)
    for (let j = 0; j < h; j++) {
      const y = j
      const cut = w * (j % 2 ? 0.35 : 0.65)
      box(x + (cut - w) / 2, y, z, cut - 0.04, 0.966, w, pick(stone))
      box(x + cut / 2, y, z, w - cut - 0.04, 0.966, w, pick(stone))
    }
    box(x, 0, z, w + 0.28, 0.74, w + 0.28, 0x7183ab)
    box(x, 0.72, z, w + 0.35, 0.18, w + 0.35, 0xb7cfe5)
    box(x, h - 0.61, z, w + 0.28, 0.21, w + 0.28, 0x8097ad)
    box(x, h - 0.4, z, w + 0.54, 0.44, w + 0.54, white)
    for (const side of [-1, 1]) {
      box(x + side * (w / 2 - 0.39), h - 2.27, front + f * 0.03, 0.32, 1.43, 0.12, dark)
      box(x + side * (w / 2 - 0.39), h - 2.22, front + f * 0.096, 0.12, 0.8, 0.08, gold, 'lit')
    }
    box(x, h - 3.1, front + f * 0.085, 1.4, 2.48, 0.16, paint[0])
    box(x, h - 3.4, front + f * 0.085, 0.76, 0.4, 0.16, paint[0])
    box(x, h - 0.78, front + f * 0.16, 1.72, 0.18, 0.2, gold)
    bolt(x, h - 2.68, front + f * 0.2)
    for (let i = 0; i < 5; i++) {
      const span = (w + 0.76) * (1 - i * 0.192)
      const bottom = h + i * 0.66
      box(x, bottom, z, span, 0.23, span, paint[2])
      box(x, bottom + 0.23, z, span - 0.17, 0.46, span - 0.17, i > 2 ? paint[1] : paint[0])
    }
    box(x, h + 3.26, z, 0.62, 0.35, 0.62, gold)
    banner(x, h + 3.56, z, paint, 0.92)
  }

  function castle(f: number, paint: Paint) {
    const z = -25.1 * f
    for (const side of [-1, 1]) {
      tower(side * 5.25, z, 3.7, 10, paint, f)
      tower(side * 9.5, z - 3 * f, 3.2, 6, paint, f, false)
      box(side * 8.6, 0, z - 0.8 * f, 3.8, 3, 1.8, 0xb4c9e2)
      solid(side * 8.6, z - 0.8 * f, 3.8, 1.8, 3.8)
      for (let i = 0; i < 3; i++) box(side * (7.4 + i * 1.1), 3, z - 0.8 * f, 0.65, 0.8, 1.85, white)
      box(side * 3.03, 0, z, 0.85, 7.6, 2.82, 0x8c9eb9)
      solid(side * 3.03, z, 0.85, 2.82, 7.6)
      box(side * 2.75, 6.87, z, 0.83, 0.54, 2.78, white)
      box(side * 2.47, 7.36, z, 1.26, 0.54, 2.77, 0xd3e0fa)
    }
    box(0, 7.86, z, 7.1, 1.42, 2.72, 0x94a4c8)
    box(0, 8.12, z + f * 1.35, 7, 0.93, 0.24, paint[0])
    box(0, 9.05, z, 7.1, 0.37, 3.12, white)
    for (let j = -2; j <= 2; j++) box(j * 1.38, 9.42, z, 0.84, 0.63, 2.68, pick(stone))
    box(0, 7.52, z + f * 1.55, 2.0, 2.0, 0.25, gold, 'props', Math.PI / 4)
    box(0, 7.68, z + f * 1.66, 1.68, 1.68, 0.25, paint[2], 'props', Math.PI / 4)
    bolt(0, 7.86, z + f * 1.84)
    box(0, 10.0, z, 0.3, 1.7, 0.3, dark)
    banner(0, 11.3, z, paint, 1.35)
  }

  function crate(x: number, z: number, width: number, h: number, hedge = false) {
    const depth = 1.27
    solid(x, z, width, depth, h)
    if (hedge) {
      box(x, 0, z, width, h * 0.83, depth, 0x248d2b)
      box(x, h * 0.62, z, width, h * 0.31, depth + 0.1, 0x53be27)
      for (let j = 0; j < 7; j++) box(x + (width * (j - 3)) / 7, h - 0.18, z, width / 7, 0.18, depth, pick(leaves))
    } else {
      const n = Math.ceil(width / 1.82)
      const w = width / n
      for (let j = 0; j < n; j++) {
        const cx = x - width / 2 + (j + 0.5) * w
        box(cx, 0, z, w - 0.03, h, depth, 0x9c5030)
        box(cx, 0.1, z, w - 0.18, h - 0.2, depth + 0.025, 0xcd7835)
        for (const f of [-1, 1]) {
          box(cx, h * 0.45, z + f * 0.662, w * 0.91, 0.15, 0.05, 0xffc26e, 'props', 0.61 * f)
          box(cx, h * 0.45, z + f * 0.664, w * 0.91, 0.15, 0.052, 0xf5a347, 'props', -0.61 * f)
          box(cx + f * (w / 2 - 0.14), 0, z, 0.16, h, depth + 0.12, 0xffbd62)
        }
        for (const y of [0, h - 0.145]) box(cx, y, z, w - 0.04, 0.145, depth + 0.115, 0xfba347)
      }
    }
  }

  function classroom(x: number, z: number, paint: Paint) {
    shade(x, z, 4.5, 4.5)
    const turquoise = 0x43f9ff
    for (const [i, c] of [dark, paint[1], turquoise, paint[2]].entries()) {
      const w = 3.26 - i * 0.27
      box(x, 0, z, w, 0.04 + i * 0.016, w, c, 'lit')
    }
    for (const f of [-1, 1]) {
      for (const dx of [-1, 1]) {
        box(x + dx * 1.38, 0, z + f * 1.38, 0.3, 0.23, 0.3, dark)
        box(x + dx * 1.38, 0.23, z + f * 1.38, 0.26, 0.12, 0.26, turquoise, 'lit')
      }
    }
    const book = new T.Group()
    animate(book, (t) => {
      book.position.set(x, 1.53 + Math.sin(t * 2.8) * 0.14, z)
      book.rotation.y = Math.sin(t * 1.5) * 0.38
      book.rotation.x = -0.22
    })
    for (const f of [-1, 1]) {
      box(0.52 * f, -0.6, 0, 1.1, 1.29, 0.2, dark, 'lit', 0.15 * f, book)
      box(0.52 * f, -0.53, 0, 1, 1.19, 0.28, 0x27dbfd, 'lit', 0.15 * f, book)
      box(0.5 * f, -0.43, 0, 0.92, 1.04, 0.31, white, 'lit', 0.15 * f, book)
      for (let j = 0; j < 3; j++)
        box(0.5 * f, 0.27 - j * 0.22, 0, 0.57, 0.078, 0.34, 0x4788c1, 'lit', 0.15 * f, book)
    }
    for (let j = 0; j < 9; j++) {
      const t = (j * Math.PI * 2) / 9
      box(
        x + Math.cos(t) * 1.02,
        0.14 + rand() * 0.75,
        z + Math.sin(t) * 1.02,
        0.075,
        0.075,
        0.075,
        turquoise,
        'lit',
      )
    }
  }

  // The cup sits beyond the chequered line so the course has a visible
  // destination through the last two arches.
  function trophy(z: number) {
    box(0, 0, z, 4.4, 0.28, 3.8, dark)
    box(0, 0.28, z, 3.68, 0.86, 3.21, blue[0])
    box(0, 1.14, z, 3.98, 0.22, 3.44, dark)
    box(0, 1.36, z, 2.38, 0.26, 2.05, gold)
    box(0, 1.62, z, 1.18, 0.95, 1.18, gold)
    box(0, 2.57, z, 2.35, 0.4, 1.96, 0xff950f)
    box(0, 2.97, z, 3.54, 0.6, 2.73, gold)
    box(0, 3.57, z, 4.32, 1.68, 3.41, 0xffc90c)
    box(0, 5.25, z, 4.63, 0.34, 3.62, gleam)
    for (const f of [-1, 1]) {
      box(f * 2.7, 4.57, z, 1.22, 0.32, 0.6, gold)
      box(f * 3.13, 3.5, z, 0.35, 1.07, 0.6, gold)
      box(f * 2.42, 3.28, z, 1.47, 0.4, 0.6, gold)
      box(f * 1.72, 3.57, z + 1.71, 0.21, 1.67, 0.08, gleam, 'lit')
      box(f * 5.42, 0, z, 0.22, 4.9, 0.22, dark)
      banner(f * 5.42, 4.5, z, blue, 1.18)
    }
    box(0, 3.32, z + 1.69, 1.58, 1.58, 0.11, 0xf17b13, 'props', Math.PI / 4)
    bolt(0, 3.46, z + 1.82)
    const glints = new T.Group()
    animate(glints, (t) => {
      glints.position.set(0, 4 + Math.sin(t * 2.9) * 0.4, z)
      glints.rotation.y = t * 0.57
    })
    for (let i = 0; i < 32; i++) {
      const px = Math.sin(i * 2.4) * 3.94,
        pz = Math.cos(i * 2.4) * 3.94
      box(px, Math.sin(i) * 2.1, pz, 0.14, 0.14, 0.14, i % 2 ? gleam : white, 'lit', 0.71, glints)
    }
  }

  function gate(z: number, end: boolean) {
    const paint = end ? blue : jade
    for (const s of [-1, 1]) {
      const x = s * 7.23
      solid(x, z, 1.55, 1.8, 8.9)
      box(x, 0, z, 1.2, 8.8, 1.32, dark)
      box(x, 0, z, 1.6, 1.37, 1.9, paint[2])
      box(x, 1.37, z, 1.69, 0.29, 1.93, white)
      box(x, 1.66, z + 0.7, 0.8, 5.8, 0.25, paint[1], 'lit')
      box(x, 7.43, z, 1.69, 0.42, 1.93, white)
      box(x, 7.85, z, 1.52, 1.47, 1.6, paint[0])
      box(x, 9.32, z, 1.78, 0.3, 1.98, gold)
      box(x - s * 0.82, 6.66, z, 1.65, 1.05, 1.26, dark, 'props', s * 0.72)
      banner(x, 9.57, z, paint)
    }
    box(0, 7.18, z, 13.7, 1.48, 1.34, dark)
    box(0, 7.38, z, 13.74, 1.04, 1.49, paint[0])
    box(0, 7.17, z, 13.5, 0.15, 1.41, end ? gleam : jade[1], 'lit')
    if (end) {
      for (let j = 0; j < 26; j++)
        for (let k = 0; k < 2; k++) {
          const x = (j - 12.5) * 0.5
          const colour = (j + k) % 2 ? 0xffffff : 0x132849
          box(x, 7.4 + k * 0.5, z, 0.5, 0.5, 1.52, colour)
          box(x, 0, z + 0.5 * k, 0.5, 0.04, 0.5, colour, 'terrain')
        }
    } else {
      for (const s of [-1, 1])
        for (let j = 0; j < 3; j++) {
          box(s * (4.75 - j * 1.2), 7.78, z, 1.06, 0.29, 1.54, white, 'lit', s * 0.68)
        }
      box(0, 6.98, z, 1.79, 1.79, 1.65, gold, 'props', Math.PI / 4)
      box(0, 7.12, z, 1.51, 1.51, 1.7, dark, 'props', Math.PI / 4)
      bolt(0, 7.22, z + 0.9)
    }
  }

  return { tree, meadow, castle, crate, classroom, gate, trophy }
}
