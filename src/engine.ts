import * as T from 'three'
import { makeWorld } from './world'
import { makeModels } from './models'
import { Match, distance, type Cue, type Runner, type Mode, emptyBoosts } from './match'
import { $, save, sfx, icon, buffs, label, power } from './views'

const canvas = $('game') as HTMLCanvasElement
const map = ($('map') as HTMLCanvasElement).getContext('2d')!
const keys = new Set<string>()
let renderer: T.WebGLRenderer
let jump = false,
  dash = false,
  drag = false
const axis = (pos: string, neg: string) => Number(keys.has(pos)) - Number(keys.has(neg))
const direction = (angle: number) => Math.atan2(Math.sin(angle), Math.cos(angle))
function clear() {
  keys.clear()
  dash = jump = drag = false
}

export class Game {
  scene = new T.Scene()
  camera = new T.PerspectiveCamera(61, 1, 0.09, 175)
  rear = new T.PerspectiveCamera(36, 2.4, 0.15, 45)
  slow = 0
  limit = Infinity
  stuckFor = 0
  stage: ReturnType<typeof makeWorld>
  models: ReturnType<typeof makeModels>
  match: Match
  live = false
  started = false
  nearPad = false
  yaw = 0
  view = 0
  tilt = 0
  rise = 0
  cameraDist = 5.8
  last = 0
  frame = 0
  remainder = 0
  toastTime = 0
  names: HTMLElement[] = []
  constructor(
    mode: Mode,
    public finish: () => void,
    public learn: () => void,
  ) {
    if (!renderer) {
      renderer = new T.WebGLRenderer({
        canvas,
        antialias: true,
        alpha: false,
        powerPreference: 'high-performance',
      })
      renderer.shadowMap.type = T.PCFShadowMap
    }
    this.stage = makeWorld(this.scene, mode)
    this.match = new Match(mode, this.stage, save.easy, this.cue)
    this.match.boosts = { ...save.queue }
    save.queue = emptyBoosts()
    this.models = makeModels(this.scene, this.match, [0xffc201, 0x80ff06, 0xff54bd, 0x9b58ff][save.palette])
    this.resize()
    $('minimap').hidden = mode === 'run'
    $('mirror').hidden = mode !== 'run'
    $('labels').replaceChildren()
    this.names = this.match.runners.map((a) => {
      const tag = document.createElement('span')
      if (a.id && !a.zombie) {
        tag.textContent = a.name
        tag.className = 'nametag ' + (a.side === 1 ? 'blue' : 'red')
        $('labels').append(tag)
      }
      return tag
    })
    $('score').innerHTML =
      mode === 'flag'
        ? '<div class="points"><span class="blue">' +
          icon('flag') +
          ' Blue <b id="us"></b></span><i>VS</i><span class="red"><b id="them"></b> Red ' +
          icon('flag') +
          '</span></div>'
        : '<div class="track chip"><i class="art zombie"></i><div class="progress"><i id="metres"></i></div>' +
          icon('flag') +
          '</div>'
    $('active').innerHTML = buffs
      .map(
        (k) =>
          '<span id="buff' +
          k +
          '" class="buff ' +
          k +
          '">' +
          icon(k) +
          power[k] +
          ' <b id="time' +
          k +
          '"></b></span>',
      )
      .join('')
    $('intro').innerHTML =
      '<div class="chip"><kbd>W A S D</kbd> Move to start &nbsp; • &nbsp; Drag mouse to look</div>'
    $('toast').hidden = true
    this.models.animate(0.25)
    this.resume()
  }
  resize() {
    const aspect = innerWidth / innerHeight
    this.camera.aspect = aspect
    this.camera.updateProjectionMatrix()
    renderer.shadowMap.enabled = save.quality && this.limit > 550000
    renderer.setPixelRatio(
      Math.min(
        window.devicePixelRatio,
        save.quality ? 1.6 : 1,
        Math.sqrt(Math.min(this.limit, save.quality ? 3000000 : 720000) / (innerWidth * innerHeight)),
      ),
    )
    renderer.setSize(innerWidth, innerHeight, false)
  }
  key(code: string, down: boolean) {
    if (!this.live) return
    if (!down) {
      keys.delete(code)
      return
    }
    if (code === 'KeyQ') this.yaw += Math.PI
    if (code === 'Space') jump = true
    if (code.startsWith('Shift')) dash = true
    keys.add(code)
  }
  pointer(e: PointerEvent) {
    if (!this.live) return
    if (e.type === 'pointerdown') {
      drag = true
      canvas.setPointerCapture(e.pointerId)
      if (e.button === 2) dash = true
    } else if (e.type === 'pointermove' && drag) {
      this.yaw += e.movementX * 0.005
      this.tilt = T.MathUtils.clamp(this.tilt + e.movementY * 0.014, -1.7, 1.65)
    } else if (e.type !== 'pointermove') drag = false
  }
  cue = (cue: Cue, msg?: string, at?: Runner) => {
    if (msg) {
      label('toast', msg)
      $('toast').hidden = false
      this.toastTime = 1.9
    }
    if (at) this.models.burst(at, cue === 'star' ? 9 : 35, at.side === 1 ? 0xffcc00 : 0xff3458)
    if (cue === 'score' || cue === 'grab' || cue === 'checkpoint') sfx.say(cue)
    else if (cue !== 'notice' && cue !== 'finish') sfx.fx(cue)
    if (save.turn && this.match.mode === 'flag' && at === this.match.player) {
      if (cue === 'grab') this.yaw = Math.PI
      else if (cue === 'score' || cue === 'notice') this.yaw = 0
    }
  }
  pause() {
    this.live = false
    clear()
    cancelAnimationFrame(this.frame)
  }
  resume() {
    this.live = true
    this.last = performance.now()
    clear()
    this.frame = requestAnimationFrame(this.animate)
  }
  destroy() {
    this.pause()
    this.stage.dispose()
    this.scene.traverse((obj) => {
      if (obj instanceof T.Mesh) {
        obj.geometry.dispose()
        obj.material.dispose()
        if (obj instanceof T.InstancedMesh) obj.dispose()
      }
    })
    renderer.renderLists.dispose()
    $('labels').replaceChildren()
  }
  animate = (now: number) => {
    if (!this.live) return
    const dt = Math.max(0.001, Math.min(0.1, (now - this.last) / 1000))
    if (dt > 0.045) this.slow++
    else this.slow = Math.max(0, this.slow - 2)
    if (this.slow > 20 && this.limit > 315000) {
      this.limit = this.limit > 1050000 ? 1050000 : this.limit > 540000 ? 540000 : 315000
      this.slow = 0
      this.resize()
    }
    this.last = now
    const m = this.match,
      p = m.player
    this.yaw += axis('ArrowRight', 'ArrowLeft') * dt * 2.7
    const forward = axis('KeyW', 'KeyS') + axis('ArrowUp', 'ArrowDown'),
      right = axis('KeyD', 'KeyA')
    if (forward || right || jump || dash) this.started = true
    this.view += direction(this.yaw - this.view) * (1 - Math.exp(-dt * 13))
    const before = { x: p.x, z: p.z }
    this.remainder += dt
    while (this.remainder >= 1 / 60) {
      if (this.started) {
        // Keep keyboard steering relative to the intended heading during a quick turn.
        m.tick(1 / 60, {
          x: Math.sin(this.yaw) * forward + Math.cos(this.yaw) * right,
          z: -Math.cos(this.yaw) * forward + Math.sin(this.yaw) * right,
          jump,
          dash,
        })
        jump = dash = false
      }
      this.remainder -= 1 / 60
    }
    if ((forward || right) && distance(before, p) < dt && dt >= 1 / 60 && !p.stun) this.stuckFor += dt
    else if (distance(before, p) > dt || (!forward && !right)) this.stuckFor = 0
    this.toastTime -= dt
    this.stage.update(dt)
    this.models.animate(dt, this.view)
    this.follow(dt)
    this.render()
    this.hud()
    if (m.done) {
      this.pause()
      this.finish()
      return
    }
    if (distance(p, m.pad) < 1.55 && p.y < 0.4) {
      if (!this.nearPad) {
        this.nearPad = true
        this.learn()
        return
      }
    } else this.nearPad = false
    this.frame = requestAnimationFrame(this.animate)
  }
  render() {
    renderer.render(this.scene, this.camera)
    if (this.match.mode === 'run') this.rearView()
  }
  // A second view on the same canvas keeps the pack visible without forcing
  // the player to turn away from the next jump. Reuse the main shadow map.
  rearView() {
    const m = this.match
    const pack = m.runners.slice(4)
    const gap = Math.min(...pack.map((a) => distance(a, m.player)))
    label('pack', 'Zombies • ' + Math.round(gap) + ' m')
    const near = Math.min(...pack.map((a) => a.z))
    const x = pack.reduce((total, a) => total + a.x, 0) * 0.25
    const rect = $('mirror').getBoundingClientRect()
    const c = this.rear
    c.position.set(x, 3.2, near - 4.8)
    c.lookAt(x, 1.14, near + 0.75)
    c.aspect = rect.width / rect.height
    c.updateProjectionMatrix()
    renderer.shadowMap.autoUpdate = false
    renderer.setScissorTest(true)
    renderer.setViewport(rect.x, innerHeight - rect.bottom, rect.width, rect.height)
    renderer.setScissor(rect.x, innerHeight - rect.bottom, rect.width, rect.height)
    renderer.render(this.scene, c)
    renderer.setViewport(0, 0, innerWidth, innerHeight)
    renderer.setScissorTest(false)
    renderer.shadowMap.autoUpdate = true
  }
  follow(dt: number) {
    const p = this.match.player,
      c = this.camera
    const sx = Math.sin(this.view),
      sz = -Math.cos(this.view)
    this.rise += (Math.max(0, p.y) - this.rise) * (1 - Math.exp(-dt * 9))
    const y = 3.45 + this.tilt + this.rise * 0.62
    let dist = 5.85
    // Shorten the boom when a tower would hide the runner.
    for (let d = 0.8; d < dist; d += 0.22) {
      const x = p.x - sx * d,
        z = p.z - sz * d
      if (
        this.stage.blocks.some(
          (b) =>
            b.h > 1.65 &&
            Math.abs(x - b.x) < b.w * 0.5 + 0.25 &&
            Math.abs(z - b.z) < b.d * 0.5 + 0.25 &&
            b.h > 1.2 + this.rise + ((y - 1.2 - this.rise) * d) / dist - 0.22,
        )
      ) {
        dist = Math.max(1.05, d - 0.25)
      }
    }
    this.cameraDist = Math.min(dist, this.cameraDist + dt * 11)
    const proximity = this.cameraDist / 5.85
    c.position.set(
      p.x - sx * this.cameraDist,
      Math.min(6.18, y + (1 - proximity) * 0.68),
      p.z - sz * this.cameraDist,
    )
    c.lookAt(p.x + sx * 2.2 * proximity, 0.91 + this.rise * 0.55, p.z + sz * 2.2 * proximity)
    c.fov += ((p.dash ? 73 : 61) - c.fov) * (1 - Math.exp(-dt * 11))
    c.updateProjectionMatrix()
  }
  hud() {
    const m = this.match,
      p = m.player
    $('intro').hidden = this.started
    $('toast').hidden = this.toastTime <= 0
    label('collected', m.coins)
    if (m.mode === 'flag') {
      label('us', m.blue)
      label('them', m.red)
      const mate = m.carrier(1),
        foe = m.carrier(-1)
      label(
        'goal',
        p.carry
          ? 'Bring it to blue base!'
          : mate
            ? 'Protect ' + mate.name + '!'
            : foe
              ? 'Tag ' + foe.name + ' to save our flag!'
              : 'Grab the red flag • First to 2',
      )
    } else {
      $('metres').style.width = Math.max(0, -p.z / 1.4) + '%'
      label(
        'goal',
        m.checkpoint === 3 ? 'Sprint to the finish!' : 'Jump the blocks • Gate ' + (m.checkpoint + 1) + ' of 3',
      )
    }
    const hurdle =
      p.y < 0.2 &&
      this.stage.blocks.some(
        (b) =>
          b.h <= 1.55 &&
          Math.abs(p.x - b.x) < b.w / 2 + 0.4 &&
          (p.z - b.z) * Math.cos(this.yaw) > 0 &&
          Math.abs(p.z - b.z) < 5.4,
      )
    if (hurdle) label('goal', 'Space • Jump or steer around!')
    else if (this.stuckFor > 0.55) label('goal', 'Try turning with Q')
    $('dash').classList.toggle('cooling', p.cooldown > 0)
    for (const k of buffs) {
      $('buff' + k).hidden = !m.boosts[k]
      label('time' + k, Math.ceil(m.boosts[k]) + 's')
    }
    const v = new T.Vector3()
    for (const a of m.runners) {
      if (!a.id || a.zombie) continue
      const tag = this.names[a.id]
      v.set(a.x, a.y + 2.35, a.z).project(this.camera)
      const d = distance(a, p)
      tag.hidden = v.z > 1 || v.z < 0 || v.y > 0.72 || d > 20 || d < 1.6 || (v.y < 0.2 && Math.abs(v.x) < 0.12)
      if (!tag.hidden) {
        tag.style.left = (v.x + 1) * 50 + '%'
        tag.style.top = (1 - v.y) * 50 + '%'
        tag.style.opacity = String(Math.min(1, (20 - d) / 6))
      }
    }
    if (m.mode !== 'flag') return
    const g = map
    g.setTransform(5.85, 0, 0, 5.85, 135, 175)
    g.clearRect(-24, -31, 48, 62)
    for (const s of [-1, 1]) {
      g.fillStyle = s === 1 ? '#1771f6' : '#f25461'
      g.fillRect(-14, s * 19 - 7, 28, 14)
      g.fillStyle = '#fffbda'
      g.fillRect(-1.7, s * 20 - 1.7, 3.4, 3.4)
    }
    g.fillStyle = '#5eab95'
    g.fillRect(-13, -5, 26, 10)
    g.fillStyle = '#a3cadf'
    for (const x of [-9, 0, 9]) for (const z of [-12, 5]) g.fillRect(x - 2, z, 4, 7)
    for (const a of [...m.runners].reverse()) {
      g.beginPath()
      if (a.id) g.arc(a.x, a.z, a.carry ? 1.85 : 1.28, 0, 2 * Math.PI)
      else {
        const vertex = (angle: number, len: number) =>
          g.lineTo(a.x + Math.sin(angle + this.yaw) * len, a.z - Math.cos(angle + this.yaw) * len)
        vertex(0, 3.2)
        vertex(2.35, 2.7)
        vertex(Math.PI, 1.15)
        vertex(-2.35, 2.7)
        g.closePath()
      }
      g.strokeStyle = a.carry ? '#ffeb33' : '#061c44'
      g.lineWidth = 0.55
      g.fillStyle = !a.id ? '#fff22f' : a.side === 1 ? '#52edff' : '#ff7399'
      g.fill()
      g.stroke()
    }
  }
}
