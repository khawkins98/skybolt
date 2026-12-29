import * as T from 'three'
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js'
import { type Runner, type Match } from './match'

const navy = 0x102048,
  white = 0xf6faff,
  gold = 0xffc201,
  black = 0x080d26,
  skin = 0x83d72e
const blue = 0x0862f7,
  red = 0xff2342

// One matrix per moving part. Batch every character together, including the
// small helmet details, so the team size adds no material switches.
export function makeModels(scene: T.Scene, match: Match, scarfColour = gold) {
  const rig = new T.Group()
  const rounded = new T.InstancedMesh(
    new RoundedBoxGeometry(1, 1, 1, 1, 0.115),
    new T.MeshStandardMaterial({ roughness: 0.43, metalness: 0.1 }),
    430,
  )
  rounded.frustumCulled = false
  rounded.castShadow = true
  rounded.receiveShadow = true
  // Dither an opponent or team-mate only while they are between the camera
  // and the player. Keep full shadows, depth testing and the same draw call.
  const runnerCenters = new T.InstancedBufferAttribute(new Float32Array(430 * 4), 4)
  rounded.geometry.setAttribute('runnerCenter', runnerCenters)
  const focus = new T.Vector3()
  rounded.material.onBeforeCompile = (shader) => {
    shader.uniforms.playerFocus = { value: focus }
    shader.vertexShader =
      'attribute vec4 runnerCenter; uniform vec3 playerFocus; varying float coverage;\n' +
      shader.vertexShader.replace(
        '#include <begin_vertex>',
        `
        #include <begin_vertex>
        vec3 sight = normalize(cameraPosition - playerFocus);
        vec3 offset = runnerCenter.xyz - playerFocus;
        float along = dot(offset,sight);
        float lateral = length(offset - sight*along);
        coverage = runnerCenter.w > .5 && along > 0. && along < distance(cameraPosition,playerFocus)
          ? smoothstep(.54,1.34,lateral) : 1.;
      `,
      )
    shader.fragmentShader =
      'varying float coverage;\n' +
      shader.fragmentShader.replace(
        '#include <clipping_planes_fragment>',
        `
      #include <clipping_planes_fragment>
      if(coverage < .999 && fract(52.982 * fract(dot(gl_FragCoord.xy,vec2(.06711,.00584)))) > .11 + .89 * coverage) discard;
    `,
      )
  }
  scene.add(rounded)
  const parts: T.Object3D[] = []
  function bone(parent: T.Object3D, x = 0, y = 0, z = 0) {
    const o = new T.Object3D()
    parent.add(o)
    o.position.set(x, y, z)
    return o
  }
  function block(parent: T.Object3D, c: number, x: number, y: number, z: number, w: number, h: number, d: number) {
    const o = bone(parent, x, y, z)
    o.scale.set(w, h, d)
    rounded.setColorAt(parts.length, new T.Color(c))
    parts.push(o)
    return o
  }
  const shadeMat = new T.MeshBasicMaterial({
    transparent: true,
    opacity: 0.22,
    color: 0x30163d,
    depthWrite: false,
  })
  const shadeGeo = new T.CircleGeometry(0.65, 20)
  const shell = new T.SphereGeometry(1, 20, 16)
  const bubble = new T.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    vertexShader: `varying float facing;
      void main(){
        vec4 mv = modelViewMatrix*vec4(position,1.);
        facing = max(0.,dot(normalMatrix*normal,normalize(-mv.xyz)));
        gl_Position=projectionMatrix*mv;
      }`,
    fragmentShader: `varying float facing;
      void main(){gl_FragColor=vec4(0.06,0.93,1.,.04+.85*pow(1.-facing,3.));}`,
  })
  function model(a: Runner) {
    const first = parts.length
    const root = bone(rig),
      body = bone(root, 0, 0.98),
      head = bone(body, 0, 0.61)
    const z = a.zombie,
      paint = z ? 0x8633bd : a.side === 1 ? blue : red
    const band = a.id === 0 ? scarfColour : a.side === 1 ? 0x13eef0 : 0xff9a35
    const shade = new T.Mesh(shadeGeo, shadeMat),
      shield = new T.Mesh(shell, bubble)
    shade.rotation.x = -Math.PI * 0.5
    shield.scale.set(1.05, 1.27, 1.05)
    scene.add(shade, shield)
    block(body, paint, 0, 0, 0, 0.69, 0.66, 0.48)
    const scarf = bone(body, -0.14, 0.28, 0.3)
    const limbs = [-1, 1].map((s) => {
      const arm = bone(body, 0.48 * s, 0.16),
        leg = bone(body, 0.19 * s, -0.29)
      block(arm, paint, 0, -0.08, 0, 0.28, 0.33, 0.32)
      block(arm, z ? skin : navy, 0, -0.32, 0, 0.24, 0.31, 0.24)
      block(arm, z ? skin : paint, 0, -0.53, 0, 0.34, 0.36, 0.38)
      block(leg, navy, 0, -0.18, 0, 0.26, 0.37, 0.31)
      block(leg, z ? 0x443347 : paint, 0, -0.45, -0.04, 0.36, 0.32, 0.5)
      if (!z) {
        block(leg, navy, 0, -0.615, -0.04, 0.36, 0.1, 0.51)
        block(leg, white, 0, -0.34, -0.05, 0.37, 0.08, 0.51)
        block(arm, white, 0, -0.42, 0, 0.353, 0.083, 0.392)
        block(arm, navy, 0, -0.54, -0.185, 0.18, 0.17, 0.08)
      }
      return { arm, leg, s }
    })
    if (z) {
      block(head, skin, 0, 0, 0, 1.01, 0.92, 0.89)
      block(head, 0x331341, 0, -0.2, -0.44, 0.44, 0.22, 0.07)
      block(head, 0xff5564, 0, -0.27, -0.48, 0.21, 0.08, 0.02)
      block(head, white, -0.11, -0.13, -0.49, 0.08, 0.09, 0.04)
      for (const s of [-1, 1]) {
        block(head, 0x4c8126, 0.23 * s, 0.09, -0.44, 0.246, 0.27, 0.055)
        block(head, white, 0.23 * s, 0.096, -0.47, 0.182, 0.195, 0.055)
        block(head, skin, 0.51 * s, -0.08, 0, 0.15, 0.23, 0.22)
      }
    } else {
      block(head, paint, 0, 0.012, 0, 1.1, 0.96, 0.93)
      block(head, navy, 0, -0.045, -0.158, 1.09, 0.77, 0.71)
      block(head, black, 0, -0.05, -0.244, 1.06, 0.7, 0.62)
      block(head, white, 0, 0.37, -0.456, 0.41, 0.19, 0.09)
      block(head, navy, 0, 0, 0.438, 0.68, 0.37, 0.09)
      block(head, paint, 0, 0.04, 0.48, 0.59, 0.22, 0.09)
      block(body, navy, 0, -0.245, 0, 0.71, 0.13, 0.5)
      block(body, white, 0, 0.08, -0.24, 0.39, 0.29, 0.05)
      block(body, band, 0, 0.274, 0, 0.86, 0.21, 0.74)
      block(scarf, band, 0, 0, 0.31, 0.26, 0.09, 0.7)
      block(scarf, band, 0.19, -0.06, 0.22, 0.16, 0.08, 0.59).rotation.y = 0.34
      for (const s of [-1, 1]) {
        block(head, a.side === 1 ? 0x58ffff : 0xffc443, 0.225 * s, -0.028, -0.556, 0.138, 0.307, 0.044)
        block(head, white, 0.55 * s, -0.04, 0, 0.18, 0.42, 0.42)
        block(head, paint, 0.63 * s, -0.04, 0, 0.12, 0.33, 0.34)
        block(head, band, 0.56 * s, 0.266, -0.21, 0.025, 0.165, 0.075).rotation.x = 0.53
      }
      // Lightning bolt on the back of the helmet.
      block(head, gold, 0.024, 0.094, 0.544, 0.11, 0.235, 0.03).rotation.z = -0.55
      block(head, gold, -0.006, 0.002, 0.544, 0.211, 0.075, 0.03)
      block(head, gold, -0.026, -0.086, 0.544, 0.11, 0.225, 0.03).rotation.z = -0.55
    }
    const end = parts.length
    return (t: number, dt: number) => {
      for (let i = first; i < end; i++) runnerCenters.setXYZW(i, a.x, a.y + 1, a.z, a.id)
      if (!a.id) focus.set(a.x, a.y + 1, a.z)
      const stride = a.air > 0.08 ? 0.72 : a.moving ? Math.sin(a.stride) : 0
      root.position.set(a.x, a.y, a.z)
      const delta = -a.heading - root.rotation.y
      if (t === 0) root.rotation.y = -a.heading
      root.rotation.y += Math.atan2(Math.sin(delta), Math.cos(delta)) * (1 - Math.exp(-dt * 20))
      body.rotation.x = a.dash ? -0.55 : a.moving ? -0.18 : -0.035
      body.rotation.z = 0.047 * stride
      body.position.y = 0.99 + 0.06 * Math.abs(stride) + 0.021 * Math.sin(t * 4 + a.id)
      head.rotation.z = z ? Math.sin(5 * t + a.id) * 0.17 : -stride * 0.065
      head.rotation.x = -body.rotation.x * 0.8
      scarf.rotation.set((a.moving ? 0 : 0.65) + Math.sin(19 * t) * 0.15, Math.sin(t * 9) * 0.3, 0)
      for (const { arm, leg, s } of limbs) {
        leg.rotation.x = s * stride * 0.97
        arm.rotation.x = z ? 1.4 + 0.12 * stride : a.carry && s === 1 ? 1.35 : -s * stride * 1.1
        arm.rotation.z = s * (0.11 + Math.abs(stride) * 0.21)
      }
      shade.position.set(a.x, 0.092, a.z)
      shade.visible = a.y >= 0 && match.terrain.floor(a.x, a.z) !== null
      shield.position.set(a.x, a.y + 1, a.z)
      shield.visible = match.shield(a)
    }
  }
  const bots = match.runners.map(model)
  rounded.count = parts.length
  const flags =
    match.mode === 'flag'
      ? [1, -1].map((side) => {
          const group = new T.Group()
          const c = side === 1 ? blue : red
          const pole = new T.Mesh(
            new T.CylinderGeometry(0.064, 0.07, 3.6, 10),
            new T.MeshStandardMaterial({ color: 0xe9f3ff }),
          )
          pole.position.y = 1.8
          const tip = new T.Mesh(new T.OctahedronGeometry(0.2), new T.MeshStandardMaterial({ color: gold }))
          tip.position.y = 3.62
          const cloth = new T.Mesh(
            new T.PlaneGeometry(2.1, 1.28, 18, 2),
            new T.MeshStandardMaterial({ color: c, side: T.DoubleSide, roughness: 0.9 }),
          )
          cloth.position.set(1.06, 2.81, 0)
          cloth.castShadow = true
          const bolt = new T.Shape()
          bolt.moveTo(0.1, 0.45)
          bolt.lineTo(-0.36, -0.09)
          bolt.lineTo(-0.08, -0.09)
          bolt.lineTo(-0.15, -0.44)
          bolt.lineTo(0.35, 0.07)
          bolt.lineTo(0.07, 0.07)
          bolt.closePath()
          const emblem = new T.Mesh(
            new T.ShapeGeometry(bolt),
            new T.MeshBasicMaterial({ color: white, side: T.DoubleSide }),
          )
          const back = emblem.clone()
          group.add(pole, tip, cloth, emblem, back)
          scene.add(group)
          return (t: number, view: number) => {
            const a = match.carrier(side === 1 ? -1 : 1)
            // Hide an idle flag only if it is between the lens and the player.
            const dx = -match.player.x,
              dz = side * 20 - match.player.z
            const behind = dz * Math.cos(view) - dx * Math.sin(view)
            const lateral = dx * Math.cos(view) + dz * Math.sin(view)
            group.visible = !!a || Math.abs(lateral) > 2.7 || behind > 6.8 || behind < 0
            if (a) {
              group.position.set(a.x + 0.58 * Math.cos(a.heading), a.y + 0.85, a.z + 0.58 * Math.sin(a.heading))
              group.rotation.y = -a.heading
            } else {
              group.position.set(0, 0.1, side * 20)
              group.rotation.y = side === 1 ? Math.PI : 0
            }
            group.scale.setScalar(a ? 0.68 : 1)
            const pos = cloth.geometry.attributes.position
            for (let i = 0; i < pos.count; i++)
              pos.setZ(i, Math.sin(t * 5 - pos.getX(i) * 3) * 0.1 * (pos.getX(i) + 1.05))
            pos.needsUpdate = true
            cloth.geometry.computeVertexNormals()
            for (const [j, obj] of [emblem, back].entries()) {
              obj.position.set(1.04, 2.81, Math.sin(t * 5) * 0.1 + (j ? -0.115 : 0.115))
              obj.rotation.y = Math.cos(t * 5) * 0.26
            }
          }
        })
      : []
  const disc = new T.CylinderGeometry(0.36, 0.36, 0.105, 16)
  disc.rotateX(Math.PI / 2)
  const coinMat = new T.MeshStandardMaterial({
    color: 0xffb300,
    emissive: 0x9e4800,
    metalness: 0.27,
    roughness: 0.32,
  })
  const star = new T.Shape()
  for (let i = 0; i <= 10; i++) {
    const r = i % 2 ? 0.14 : 0.267,
      x = Math.sin((i * Math.PI) / 5) * r,
      y = Math.cos((i * Math.PI) / 5) * r
    if (!i) star.moveTo(x, y)
    else star.lineTo(x, y)
  }
  const stamp = new T.ExtrudeGeometry(star, { depth: 0.115, bevelEnabled: false })
  stamp.translate(0, 0, -0.0575)
  const coins = [
    new T.InstancedMesh(disc, coinMat, match.stars.length),
    new T.InstancedMesh(stamp, new T.MeshBasicMaterial({ color: 0xffff96 }), match.stars.length),
  ]
  for (const mesh of coins) {
    mesh.frustumCulled = false
    scene.add(mesh)
  }
  const m = new T.Matrix4()
  const particles = new T.InstancedMesh(new T.BoxGeometry(1, 1, 1), new T.MeshBasicMaterial(), 240)
  particles.frustumCulled = false
  scene.add(particles)
  const spark = Array.from({ length: 240 }, () => ({ p: new T.Vector3(), v: new T.Vector3(), ttl: 0 }))
  let next = 0
  function burst(a: Runner, count = 24, colour = gold) {
    for (let i = 0; i < count; i++) {
      const s = spark[next],
        trail = count < 4
      s.p.set(a.x + (Math.random() - 0.5) * 0.7, a.y + (trail ? 0.24 : 1), a.z)
      s.v.set(Math.random() - 0.5, Math.random() * 0.92, Math.random() - 0.5).multiplyScalar(trail ? 2 : 10)
      s.ttl = trail ? 0.25 : 0.8
      particles.setColorAt(next, new T.Color(i % 3 ? colour : white))
      next = (next + 1) % spark.length
    }
    particles.instanceColor!.needsUpdate = true
  }
  burst(match.player, 1)
  function animate(dt: number, view = 0) {
    const t = match.elapsed
    for (const bot of bots) bot(t, dt)
    runnerCenters.needsUpdate = true
    rig.updateMatrixWorld()
    parts.forEach((part, i) => rounded.setMatrixAt(i, part.matrixWorld))
    rounded.instanceMatrix.needsUpdate = true
    for (const flag of flags) flag(t, view)
    let n = 0
    match.stars.forEach(({ x, z, taken }, i) => {
      if (taken) return
      const step = match.terrain.blocks.find((b) => Math.abs(x - b.x) < b.w / 2 && Math.abs(z - b.z) < b.d / 2)
      m.makeRotationY(t * 2.35 + i * 0.58).setPosition(x, (step?.h ?? 0) + 0.91 + Math.sin(t * 3 + i) * 0.13, z)
      for (const mesh of coins) mesh.setMatrixAt(n, m)
      n++
    })
    for (const mesh of coins) {
      mesh.count = n
      mesh.instanceMatrix.needsUpdate = true
    }
    for (const a of match.runners) {
      if (a.dash > 0 || (a.side === 1 && match.boosts.speed && a.moving)) burst(a, 2, 0xffb700)
      if (a.side === 1 && match.boosts.jump && a.air > 0.12) burst(a, 2, 0x78ff86)
    }
    spark.forEach((s, i) => {
      if (s.ttl <= 0) {
        m.makeScale(0, 0, 0)
      } else {
        s.ttl -= dt
        s.v.y -= 17 * dt
        s.p.addScaledVector(s.v, dt)
        const size = Math.min(0.14, Math.max(0, s.ttl * 0.47))
        m.makeRotationY(t * 6 + i)
          .scale(new T.Vector3(size, size, size))
          .setPosition(s.p)
      }
      particles.setMatrixAt(i, m)
    })
    particles.instanceMatrix.needsUpdate = true
  }
  return { animate, burst }
}
