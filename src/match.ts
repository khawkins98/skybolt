export type Mode = 'flag' | 'run'
export type Buff = 'speed' | 'shield' | 'jump'
export type Side = 1 | -1
export type Block = { x: number; z: number; w: number; d: number; h: number }
export type Terrain = { floor: (x: number, z: number) => number | null; blocks: Block[] }
export type Move = { x: number; z: number; dash: boolean; jump: boolean }
type Spot = { x: number; z: number }
export const distance = (a: Spot, b: Spot) => Math.hypot(a.x - b.x, a.z - b.z)
export const home = (side: Side) => ({ x: 0, z: side * 20 })
export const emptyBoosts = () => ({ speed: 0, shield: 0, jump: 0 })
export const medals = ['Lucian', 'Pip', 'Nova', 'Jet', 'Blaze', 'Rex', 'Ruby', 'Ace']
export class Runner {
  x = 0
  z = 0
  y = 0
  vy = 0
  heading = 0
  moving = false
  stride = 0
  safe = 0
  stun = 0
  dash = 0
  cooldown = 0
  resets = 0
  carry = false
  lane = 0
  air = 0
  score = 0
  zombie = false
  id: number
  side: Side
  get name() {
    return medals[this.id]
  }
  constructor(id: number) {
    this.id = id
    this.side = id < 4 ? 1 : -1
    this.heading = this.side === 1 ? 0 : Math.PI
  }
}
export type Cue =
  'jumpFX' | 'dash' | 'star' | 'tag' | 'grab' | 'score' | 'checkpoint' | 'splash' | 'notice' | 'finish'
export class Match {
  elapsed = 0
  blue = 0
  red = 0
  tags = 0
  coins = 0
  done = false
  checkpoint = 0
  caught = 0
  runners: Runner[] = []
  stars: { x: number; z: number; taken: boolean }[] = []
  boosts = emptyBoosts()
  get player() {
    return this.runners[0]
  }
  get pad() {
    return this.mode === 'flag' ? { x: -7, z: 16 } : { x: -5, z: 1 }
  }
  mode: Mode
  terrain: Terrain
  easy: boolean
  emit: (cue: Cue, notice?: string, at?: Runner) => void
  constructor(mode: Mode, terrain: Terrain, easy: boolean, emit: Match['emit']) {
    this.mode = mode
    this.terrain = terrain
    this.easy = easy
    this.emit = emit
    for (let i = 0; i < 8; i++) {
      const a = new Runner(i)
      this.runners.push(a)
      if (mode === 'flag') {
        a.lane = [0, -9, 9, 0, 9, -9, 0, 0][i]
        a.x = [0, -3.3, 3.3, 1.8, 3.3, -3.3, -1.8, 1.8][i]
        a.z = (i % 4 === 3 ? 14 : 17) * a.side
      } else {
        a.x = [0, -3, 3, 5.6, -4, 4, 0, 2][i]
        a.z = i < 4 ? 0 : 6.25 + (i % 3) * 0.65
        a.zombie = i >= 4
        a.heading = 0
      }
    }
    if (mode === 'flag') {
      for (const x of [-9, 0, 9]) for (const z of [-12, -8, -4, 0, 4, 8, 12]) this.star(x, z)
    } else {
      const path = [0, 0, -4, -4, 0, 0, 0, 0, 4, 4, 4, 0, 0, -4, -4, -4, -4, 0, 0, 4, 4, 0, 0, 0, 4, 4, 4]
      path.forEach((x, i) => this.star(x, -5 * (i + 1)))
    }
  }
  star(x: number, z: number) {
    this.stars.push({ x, z, taken: false })
  }
  carrier(side: Side) {
    return this.runners.find((a) => a.side === side && a.carry)
  }
  shield(a: Runner) {
    return a.safe > 0 || a.dash > 0 || (a.side === 1 && this.boosts.shield > 0)
  }
  tick(dt: number, input: Move) {
    if (this.done) return
    this.elapsed += dt
    for (const k of Object.keys(this.boosts) as Buff[]) this.boosts[k] = Math.max(0, this.boosts[k] - dt)
    for (const a of this.runners) {
      for (const k of ['safe', 'stun', 'cooldown', 'dash'] as const) a[k] = Math.max(0, a[k] - dt)
      if (a.id === 0) this.step(a, input, dt, 7.8)
      else if (this.mode === 'flag') this.botFlag(a, dt)
      else this.botRun(a, dt)
    }
    for (const star of this.stars) {
      if (!star.taken && distance(star, this.player) < 1.17 && this.player.y < 3.4) {
        star.taken = true
        this.coins++
        this.emit('star', undefined, this.player)
      }
    }
    if (this.mode === 'flag') this.flags()
    else this.race()
    if (this.done) this.emit('finish')
  }
  private step(a: Runner, move: Move, dt: number, speed: number) {
    const len = Math.hypot(move.x, move.z)
    a.moving = a.stun === 0 && len > 0.04
    if (a.moving) a.heading = Math.atan2(move.x, -move.z)
    if (a.stun === 0 && move.dash && !a.cooldown) {
      a.dash = 0.31
      a.cooldown = 2.6
      if (!a.id) this.emit('dash')
    }
    if (a.stun === 0 && move.jump && a.air < 0.1 && a.vy <= 0) {
      a.vy = a.side === 1 && this.boosts.jump ? 15 : 10.4
      a.air = 0.12
      if (!a.id) this.emit('jumpFX')
    }
    if (a.side === 1 && this.boosts.speed) speed *= 1.43
    if (a.dash > 0) speed *= 2.35
    if (a.moving || a.dash) {
      const step = speed * dt
      this.moveAxis(a, 'x', Math.sin(a.heading) * step)
      this.moveAxis(a, 'z', -Math.cos(a.heading) * step)
      a.stride += step * 2.15
    }
    a.air += dt
    a.vy -= 24 * dt
    const base = this.terrain.floor(a.x, a.z)
    let top = base ?? -100
    for (const b of this.terrain.blocks) {
      if (this.inside(a.x, a.z, b) && a.y >= b.h - 0.04) top = Math.max(top, b.h)
    }
    a.y += a.vy * dt
    if (a.y <= top && a.vy <= 0) {
      a.y = top
      a.vy = 0
      a.air = 0
    }
    if (a.y < -3) {
      if (this.mode === 'run') {
        a.z = -this.checkpoint * 35
        a.x = 0
      } else {
        a.x = Math.round(a.x / 9) * 9
        a.z = Math.max(-20, Math.min(20, a.z))
        if (this.terrain.floor(a.x, a.z) === null) {
          a.x = 0
          a.z = 0
        }
      }
      a.y = 0.6
      a.vy = 0
      a.dash = 0
      a.safe = 2
      if (!a.id) this.emit('splash', 'Jetpack rescue!', a)
    }
  }
  private inside(x: number, z: number, b: Block) {
    return Math.abs(x - b.x) < b.w * 0.5 + 0.32 && Math.abs(z - b.z) < b.d * 0.5 + 0.32
  }
  private moveAxis(a: Runner, key: 'x' | 'z', amount: number) {
    const x = a.x + (key === 'x' ? amount : 0),
      z = a.z + (key === 'z' ? amount : 0)
    if (a.y < -0.15) return
    if (this.terrain.blocks.some((b) => a.y < b.h - 0.04 && this.inside(x, z, b))) return
    if ((a.id !== 0 || this.easy) && this.terrain.floor(x, z) === null) return
    a[key] += amount
  }
  // Match each approach to the bridge it's heading for. Change lanes on
  // open turf so a wayward target can't pull the bot off the side of a bridge.
  private waypoint(a: Runner, target: Spot, lane: number): Spot {
    const bridge = Math.abs(a.z) > 4 && Math.abs(a.z) < 13
    const here = Math.round(a.x / 9) * 9
    if (bridge) {
      if (Math.abs(target.z - a.z) < 0.2 && Math.abs(target.x - here) < 2) return target
      const dir =
        Math.abs(target.x - here) > 4 && Math.abs(target.z - a.z) < 7 ? -Math.sign(a.z) : Math.sign(target.z - a.z)
      return { x: here, z: a.z + dir * 2 }
    }
    const crosses = Math.abs(a.z) <= 4 ? Math.abs(target.z) > 5 : target.z * Math.sign(a.z) < 12
    if (!crosses) return target
    if (Math.abs(a.x - lane) > 1.38) {
      if (Math.abs(a.z) <= 4 && Math.abs(a.z) > 1.8) return { x: a.x, z: 0 }
      return { x: lane, z: a.z }
    }
    return { x: lane, z: a.z + Math.sign(target.z - a.z) * 3 }
  }
  private botFlag(a: Runner, dt: number) {
    const side = a.side,
      role = a.id % 4
    const mate = this.carrier(side)
    const guard = role === 3 || (side === -1 && role === 2)
    const wing = role === 3 ? 1 : -1
    let danger = false
    let intruder: Runner | undefined
    let closest = Infinity
    for (const rival of this.runners) {
      if (rival.side === side || rival.stun) continue
      const d = distance(a, rival)
      if (a.z * side < 0 && d < 2.9) danger = true
      const inSector = side === 1 || (rival.x <= 0 ? -1 : 1) === wing
      if (guard && inSector && rival.z * side > 1 && d < closest) {
        closest = d
        intruder = rival
      }
    }
    let target: Spot
    let lane = a.lane
    if (a.carry) {
      target = home(side)
    } else if (guard) {
      // Red has two guards. Each covers its own half, leaving the other
      // guard free for a second attacker. Nobody chases past midfield.
      target = intruder ?? { x: wing * (4 + Math.sin(this.elapsed * 0.9) * 3), z: side * (role === 3 ? 14 : 16) }
      lane = Math.round(target.x / 9) * 9
    } else if (mate) {
      // Run ahead as a screen, then cover the home approaches.
      target = { x: a.lane * 0.75, z: side * 14 }
    } else {
      target = home(side === 1 ? -1 : 1)
    }
    const waiting = side === 1 && !guard && this.elapsed < (role === 1 ? 2 : 4)
    if (waiting) target = { x: a.lane, z: 15 }
    const next = this.waypoint(a, target, lane)
    let dx = next.x - a.x,
      dz = next.z - a.z
    // Keep team-mates from standing inside one another when screening
    // or when two defenders change assignments at the same time.
    for (const other of this.runners) {
      if (other.side !== side || other === a || other.stun || a.carry) continue
      const d = distance(a, other)
      if (d < 1.35) {
        const push = (1.35 - d) * Math.max(1, Math.hypot(dx, dz))
        // Step sideways, never brake to a standstill behind a team-mate.
        if (Math.abs(dz) >= Math.abs(dx)) dx += push * (Math.sign(a.x - other.x) || wing)
        else dz += push * (Math.sign(a.z - other.z) || wing)
      }
    }
    const speed = (guard ? 4.7 : 5.25) * (side === -1 && this.easy ? 0.82 : 1) * (a.carry ? 1.08 : 1)
    const stop = Math.hypot(dx, dz) < 0.17
    const aheadX = a.x + 1.6 * Math.sin(a.heading),
      aheadZ = a.z - 1.6 * Math.cos(a.heading)
    const hurdle = this.terrain.blocks.some((b) => b.h <= 2 && this.inside(aheadX, aheadZ, b))
    const evade = (side === 1 && this.boosts.jump > 0) || a.resets >= 2
    const jump = !stop && a.air === 0 && (hurdle || (danger && evade))
    // Let couriers break a long defensive stalemate using the same dash
    // the player has. Easy rivals learn this move later.
    const dashAfter = side === 1 ? 16 : this.easy ? 30 : 11
    const dash = !guard && !stop && danger && !a.cooldown && !a.safe && this.elapsed > dashAfter
    this.step(a, { x: stop ? 0 : dx, z: stop ? 0 : dz, jump, dash }, dt, speed)
  }
  private flags() {
    for (const a of this.runners) {
      if (a.stun || a.y < -0.3) continue
      if (a.carry && distance(a, home(a.side)) < 2.1) {
        a.carry = false
        a.score++
        a.resets = 0
        if (a.id) a.lane = a.id % 2 === 0 ? 9 : -9
        if (a.side === 1) this.blue++
        else this.red++
        this.done = Math.max(this.red, this.blue) >= 2
        if (!this.done)
          this.emit(
            a.side === 1 ? 'score' : 'notice',
            a.name + ' scores for ' + (a.side === 1 ? 'Blue!' : 'Red!'),
            a,
          )
        if (this.done) return
      } else if (!this.carrier(a.side) && distance(a, home(a.side === 1 ? -1 : 1)) < 2.05) {
        a.carry = true
        a.safe = a.id === 0 ? 2.45 : 2.05
        if (a.id) a.lane = 0
        this.emit(
          !a.id ? 'grab' : 'notice',
          !a.id ? 'Flag secured! Head home!' : a.name + ' took the ' + (a.side === 1 ? 'red' : 'blue') + ' flag!',
          a,
        )
      }
    }
    for (const a of this.runners) {
      if (a.stun || a.y < -0.4) continue
      for (const b of this.runners) {
        if (b.side === a.side || b.stun || this.shield(b) || b.y < -0.4 || Math.abs(a.y - b.y) > 1.65) continue
        if (distance(a, b) > (!a.id ? 1.65 : 1.17)) continue
        if (b.z * a.side <= 0 && !(a.id === 0 && b.carry)) continue
        // New players can always make the first trip home. Dashing or
        // jumping also gets a runner safely through an approaching tag.
        if (!b.id && this.easy && (b.score === 0 || !b.carry)) continue
        if (!b.id && !b.carry && a.z * a.side < 13) continue
        if (!a.id) {
          this.tags++
          this.emit('tag', b.carry ? 'Blue flag saved!' : 'Tagged ' + b.name + '!', a)
        } else if (!b.id) this.emit('notice', 'Quick reset! Dash past the guards.', b)
        else if (b.carry)
          this.emit('notice', a.name + ' saved the ' + (a.side === 1 ? 'blue' : 'red') + ' flag!', a)
        b.stun = 1
        b.safe = 2.1
        b.resets++
        b.dash = 0
        b.carry = false
        b.x = [0, -3.3, 3.3, 5, 3.3, -3.3, -5, 5][b.id]
        b.z = b.side * 17
        b.y = b.vy = b.air = 0
        b.heading = b.side === 1 ? 0 : Math.PI
        // Use a free route on the next attempt.
        const partner = this.runners.find(
          (r) => r.side === b.side && r !== b && r.id && r.id % 4 <= (b.side === 1 ? 2 : 1),
        )
        b.lane = [-9, 9, 0].find((x) => x !== b.lane && x !== partner?.lane) ?? 0
      }
    }
  }
  private botRun(a: Runner, dt: number) {
    const p = this.player
    // Spread out along the track, then funnel through each gate.
    const nearGate = Math.abs(a.z) > 15 && Math.abs(a.z - Math.round(a.z / 35) * 35) < 6
    const edge = nearGate ? 4.1 : 6
    const centre = Math.max(-edge, Math.min(edge, p.x))
    const tx = a.zombie ? centre + (a.id - 5.5) * 1.24 : [0, -3.7, 3.7, 5.6][a.id]
    const jump = this.terrain.blocks.some(
      (b) =>
        b.h <= 2 && b.h > a.y && Math.abs(a.x - b.x) < b.w / 2 + 0.5 && a.z > b.z && a.z - b.z < b.d / 2 + 1.85,
    )
    const wait = !a.zombie && (a.z <= -142 || a.z < p.z - 9)
    const speed = a.zombie
      ? Math.max(4, Math.min(12, (this.easy ? 5.8 : 7.7) + (a.z - p.z - 7) * 0.4))
      : 5.6 + a.id * 0.37
    this.step(
      a,
      {
        x: wait ? 0 : (tx - a.x) * 0.55,
        z: wait ? 0 : a.zombie && a.z < p.z ? 1 : -1,
        jump: jump && !wait,
        dash: false,
      },
      dt,
      speed,
    )
    if (a.zombie && distance(a, p) < 1.38 && !this.shield(p) && Math.abs(p.y - a.y) < 1.6) {
      p.safe = 3.5
      p.vy = 9
      this.caught++
      this.emit('notice', 'Bounce! The pack fell back.', p)
      for (const chase of this.runners)
        if (chase.zombie) {
          // Place the pack on the surface, even with a crate
          // exactly seven metres behind the player.
          chase.z = Math.min(8, p.z + 7)
          chase.x = (chase.id - 5.5) * 2.4
          chase.vy = chase.y = chase.air = 0
          for (const b of this.terrain.blocks) {
            if (this.inside(chase.x, chase.z, b)) chase.y = Math.max(chase.y, b.h)
          }
        }
    }
  }
  private race() {
    if (this.player.z <= -140) {
      this.done = true
      return
    }
    const gate = Math.floor(-this.player.z / 35)
    if (gate > this.checkpoint) {
      this.checkpoint = gate
      this.emit('checkpoint', 'Gate ' + gate + ' of 3!', this.player)
    }
  }
}
