import * as T from 'three'
import type { Block } from '../match.ts'

type Layer = 'path' | 'terrain' | 'props' | 'lit' | 'distant' | 'clouds'
type Brick = [number, number, number, number, number, number, number, number]

export type Stage = ReturnType<typeof makeStage>

// A handful of batches per section of the course. The terrain and the distant
// islands never need to be drawn in the shadow pass.
export function makeStage(scene: T.Scene, racing: boolean) {
  const root = new T.Group()
  scene.add(root)
  const blocks: Block[] = []
  const batches = new Map<string, { layer: Layer; bricks: Brick[]; parent: T.Group }>()
  const ticks: ((seconds: number) => void)[] = []
  const cube = new T.BoxGeometry()
  const corners = cube.getAttribute('position')
  const tint = []
  for (let i = 0; i < corners.count; i++) {
    // A cool bounce under stone ledges and tree crowns.
    tint.push(...(corners.getY(i) < 0 ? [0.72, 0.79, 0.91] : [1, 1, 1]))
  }
  cube.setAttribute('color', new T.Float32BufferAttribute(tint, 3))

  // Nearest-neighbour blocks close up, mipmapped into a soft grain in
  // the distance. Map on a world grid so a large floor shares the same
  // pixel size as every plank and tiny flower.
  const textureSize = 64
  const pixels = new Uint8Array(textureSize * textureSize * 4)
  for (let i = 0; i < pixels.length; i += 4) {
    const n = Math.sin(i * 12.98 + 71) * 43758.5453
    const light = 253 - Math.pow(n - Math.floor(n), 5) * 38
    pixels[i] = pixels[i + 1] = pixels[i + 2] = light
    pixels[i + 3] = 255
  }
  const grain = new T.DataTexture(pixels, textureSize, textureSize)
  grain.generateMipmaps = true
  grain.minFilter = T.NearestMipMapLinearFilter
  grain.wrapS = grain.wrapT = T.RepeatWrapping
  grain.needsUpdate = true
  const surface = (vertexColors: boolean) => {
    const m = new T.MeshLambertMaterial({ vertexColors, map: grain })
    m.onBeforeCompile = (shader) => {
      shader.vertexShader = shader.vertexShader.replace(
        '#include <uv_vertex>',
        `#include <uv_vertex>
         vec3 grid = (instanceMatrix * vec4(position,1.0)).xyz;
         vMapUv = (abs(normal.y) > 0.5 ? grid.xz : (abs(normal.x) > 0.5 ? grid.zy : grid.xy)) * 0.125;`,
      )
    }
    return m
  }
  const materials = {
    props: surface(true),
    terrain: surface(true),
    path: surface(false),
    distant: new T.MeshLambertMaterial({ vertexColors: true }),
    lit: new T.MeshBasicMaterial(),
    clouds: new T.MeshLambertMaterial({ vertexColors: true, fog: false }),
  }
  const ao = new T.PlaneGeometry()
  ao.rotateX(-Math.PI / 2)
  const contact = new T.ShaderMaterial({
    vertexShader: `
      varying vec2 offset;
      void main() {
        offset = 2.0 * uv - 1.0;
        gl_Position = projectionMatrix * modelViewMatrix * instanceMatrix * vec4(position,1.0);
      }`,
    fragmentShader: `
      varying vec2 offset;
      void main() {
        vec2 d = abs(offset);
        float a = 1.0 - smoothstep(0.24,1.0, max(d.x,d.y)*0.6 + length(d)*0.4);
        gl_FragColor = vec4(0.01,0.07,0.16, a*0.76);
        #include <colorspace_fragment>
      }`,
    transparent: true,
    depthWrite: false,
  })
  const spots: Brick[] = []
  const instances: T.InstancedMesh[] = []

  let seed = racing ? 761 : 441
  function rand() {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0
    return seed / 4294967296
  }
  function pick(palette: number[]) {
    return palette[Math.floor(palette.length * rand())]!
  }

  // All y values are the bottom faces of the bricks.
  function box(
    x: number,
    y: number,
    z: number,
    w: number,
    h: number,
    d: number,
    color: number,
    layer: Layer = 'props',
    angle = 0,
    parent = root,
  ) {
    const section = racing && parent === root ? Math.floor((z + 16) / 35) : 0
    const key = parent.id + '/' + layer + '/' + section
    let batch = batches.get(key)
    if (!batch) {
      batch = { layer, parent, bricks: [] }
      batches.set(key, batch)
    }
    batch.bricks.push(
      layer === 'path' ? [x, y + h, z, w, 1, d, color, angle] : [x, y + h / 2, z, w, h, d, color, angle],
    )
  }

  function animate(group: T.Group, tick: (seconds: number) => void) {
    root.add(group)
    ticks.push(tick)
  }

  function shade(x: number, z: number, w: number, d: number) {
    spots.push([x, 0.04, z, w, 1, d, 0xffffff, 0])
  }

  function solid(x: number, z: number, w: number, d: number, h: number) {
    blocks.push({ x, z, w, d, h })
    shade(x, z, w + 2.2, d + 2.2)
  }

  function bake() {
    const matrix = new T.Matrix4()
    const c = new T.Color()
    const s = new T.Vector3()
    function add(records: Brick[], material: T.Material, parent: T.Group, geometry: T.BufferGeometry = cube) {
      const mesh = new T.InstancedMesh(geometry, material, records.length)
      for (let i = 0; i < records.length; i++) {
        const [x, y, z, w, h, d, color, angle] = records[i]!
        matrix
          .makeRotationZ(angle)
          .scale(s.set(w, h, d))
          .setPosition(x, y, z)
        mesh.setMatrixAt(i, matrix)
        mesh.setColorAt(i, c.setHex(color))
      }
      instances.push(mesh)
      parent.add(mesh)
      return mesh
    }
    for (const { bricks, parent, layer } of batches.values()) {
      const mesh = add(bricks, materials[layer], parent, layer === 'path' ? ao : cube)
      mesh.castShadow = layer === 'props'
      mesh.receiveShadow = layer === 'props' || layer === 'terrain' || layer === 'path'
    }
    batches.clear()
    add(spots, contact, root, ao)
    spots.length = 0
  }

  let elapsed = 0
  function update(dt: number) {
    elapsed += dt
    for (const tick of ticks) tick(elapsed)
  }
  function dispose() {
    scene.remove(root)
    for (const mesh of instances) mesh.dispose()
    cube.dispose()
    ao.dispose()
    grain.dispose()
    contact.dispose()
    for (const m of Object.values(materials)) m.dispose()
  }
  return { root, box, solid, blocks, pick, rand, shade, animate, bake, update, dispose }
}
