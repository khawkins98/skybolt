import { after, test } from 'node:test'
import assert from 'node:assert/strict'
import { Scene } from 'three'
import { makeWorld } from '../src/world.ts'
import { Match, distance, type Cue, type Mode } from '../src/match.ts'

// Instantiate the same bridges, gates and obstacles used by the renderer.
// No browser, mock level or GPU is necessary.
const terrain = {
  flag: makeWorld(new Scene(), 'flag'),
  run: makeWorld(new Scene(), 'run'),
}
after(() => {
  terrain.flag.dispose()
  terrain.run.dispose()
})
const idle = { x: 0, z: 0, dash: false, jump: false }
function start(mode: Mode, easy = true) {
  const events: Cue[] = []
  const game = new Match(mode, terrain[mode], easy, (cue) => events.push(cue))
  return { game, events }
}

test('even with an idle player the two teams can score and finish on their own', () => {
  for (const easy of [true, false]) {
    for (const fps of [30, 60]) {
      const { game, events } = start('flag', easy)
      const overlaps = new Map<number, number>()
      for (let frame = 0; frame < 90 * fps && !game.done; frame++) {
        game.tick(1 / fps, idle)
        for (const a of game.runners) {
          assert.notEqual(game.terrain.floor(a.x, a.z), null)
          for (const b of game.runners) {
            if (a.id <= b.id || a.side !== b.side) continue
            const key = 10 * a.id + b.id
            const count = distance(a, b) < 0.8 ? (overlaps.get(key) ?? 0) + 1 : 0
            overlaps.set(key, count)
            assert.ok(count < 2 * fps, `${a.name} stuck inside ${b.name}`)
          }
        }
      }
      assert.equal(game.done, true)
      assert.equal(Math.max(game.blue, game.red), 2)
      assert.ok(game.blue > 0)
      assert.equal(
        game.blue,
        game.runners.slice(1, 4).reduce((n, a) => n + a.score, 0),
      )
      if (!easy) assert.ok(game.red > 0)
      game.tick(1 / fps, idle)
      assert.equal(events.filter((c) => c === 'finish').length, 1)
    }
  }
})

test('the first easy trip stays safe even after a team-mate has scored', () => {
  const { game, events } = start('flag')
  game.blue = 1
  game.runners[1].score = 1
  for (let n = 0; n < 60 * 12 && !game.done; n++) {
    game.tick(1 / 60, { ...idle, z: game.player.carry ? 1 : -1, jump: Math.abs(game.player.z) < 4 })
    assert.equal(game.player.stun, 0)
  }
  assert.ok(events.includes('grab'))
  assert.equal(game.player.score, 1)
  assert.equal(game.blue, 2)
  assert.equal(game.player.carry, false)
  assert.equal(game.done, true)
})

test('tagging a flag thief saves the flag and resets them just once', () => {
  const { game, events } = start('flag')
  const thief = game.runners[4]
  Object.assign(thief, { carry: true, x: 0, z: 16.8 })
  game.tick(1 / 60, idle)
  assert.equal(game.tags, 1)
  assert.equal(thief.carry, false)
  assert.equal(thief.z, -17)
  assert.ok(thief.stun > 0 && game.shield(thief))
  game.tick(1 / 60, idle)
  assert.equal(events.filter((cue) => cue === 'tag').length, 1)
})

test('a tag can be avoided with a dash, shield or well-timed jump', () => {
  for (const action of ['none', 'dash', 'shield', 'jump']) {
    const { game } = start('flag', false)
    Object.assign(game.player, { x: 0, z: -16, carry: true, y: action === 'jump' ? 2 : 0 })
    Object.assign(game.runners[6], { x: 0, z: -16 })
    if (action === 'shield') game.boosts.shield = 10
    game.tick(1 / 60, { ...idle, dash: action === 'dash' })
    assert.equal(game.player.carry, action !== 'none', action)
    assert.equal(game.player.stun > 0, action === 'none', action)
  }
})

test('a super jump lets a team-mate vault a defender before a tag', () => {
  for (const boosted of [false, true]) {
    const { game } = start('flag')
    game.elapsed = 6
    const pip = game.runners[1]
    Object.assign(pip, { x: -9, z: -7 })
    Object.assign(game.runners[6], { x: -9, z: -9.8 })
    if (boosted) game.boosts.jump = 10
    for (let i = 0; i < 21; i++) game.tick(1 / 60, idle)
    assert.equal(pip.stun > 0, !boosted)
    if (boosted) assert.ok(pip.y > 3)
  }
})

test('Zombie Run clears all three gates and every team-mate vaults the hurdles', () => {
  const { game, events } = start('run')
  for (let n = 0; n < 60 * 30 && !game.done; n++) {
    game.tick(1 / 60, { ...idle, z: -1, jump: true })
  }
  assert.equal(game.checkpoint, 3)
  assert.equal(events.filter((cue) => cue === 'checkpoint').length, 3)
  assert.equal(events.at(-1), 'finish')
  assert.ok(game.runners.slice(1, 4).every((a) => a.z < -105))
})

test('a zombie catch bounces the player and places the pack on top of any crates', () => {
  const { game } = start('run')
  game.player.z = -20
  Object.assign(game.runners[4], { x: 0, z: -20 })
  game.tick(1 / 60, idle)
  assert.equal(game.caught, 1)
  assert.ok(game.player.safe > 0 && game.player.vy > 0)
  for (const zombie of game.runners.filter((a) => a.zombie)) {
    assert.ok(zombie.z > game.player.z + 6)
    for (const b of game.terrain.blocks) {
      if (Math.abs(zombie.z - b.z) < b.d / 2 && Math.abs(zombie.x - b.x) < b.w / 2) {
        assert.ok(zombie.y >= b.h)
      }
    }
  }
})

test('falling after a race gate rescues the player at that gate', () => {
  const { game, events } = start('run', false)
  game.player.z = -73
  game.tick(1 / 60, idle)
  game.player.x = 9
  for (let n = 0; n < 45 && !events.includes('splash'); n++) game.tick(1 / 60, idle)
  assert.ok(events.includes('splash'))
  assert.equal(game.player.x, 0)
  assert.equal(game.player.z, -70)
  assert.equal(game.checkpoint, 2)
})

test('speed and shield benefit every blue runner and expire in game time', () => {
  const ordinary = start('flag').game
  const boosted = start('flag').game
  boosted.boosts.speed = boosted.boosts.shield = 1
  const spawns = ordinary.runners.map((a) => ({ x: a.x, z: a.z }))
  for (const match of [ordinary, boosted]) match.tick(1 / 60, { ...idle, z: -1 })
  for (const a of boosted.runners) {
    const normal = distance(ordinary.runners[a.id], spawns[a.id])
    const ratio = distance(a, spawns[a.id]) / normal
    assert.ok(Math.abs(ratio - (a.side === 1 ? 1.43 : 1)) < 0.001)
    assert.equal(boosted.shield(a), a.side === 1)
  }
  for (let i = 0; i < 61; i++) boosted.tick(1 / 60, idle)
  assert.equal(boosted.boosts.speed, 0)
  assert.equal(boosted.boosts.shield, 0)
})

test('the middle route needs a jump and a player can instead use either side bridge', () => {
  const { game } = start('flag')
  for (let n = 0; n < 200; n++) game.tick(1 / 60, { ...idle, z: -1 })
  assert.ok(game.player.z > 0 && game.player.z < 1)
  for (const x of [-9, 9]) {
    const side = start('flag').game
    side.player.x = x
    for (let n = 0; n < 235; n++) side.tick(1 / 60, { ...idle, z: -1 })
    assert.ok(side.player.z < -12)
  }
})
