import './panels.css'
import { $, on, save, sfx, button, refresh, persist, icon, modal, hide, dismiss } from './views'
import { Game } from './engine'
import { classroom, safe } from './classroom'
import { questions } from './questions'
import { type Mode } from './match'

let mode: Mode = 'flag',
  game: Game | undefined
let welcomed = false
const open = () => !$('veil').hidden
function lobby() {
  if (game) save.queue = { ...game.match.boosts }
  game?.destroy()
  game = undefined
  persist()
  $('lobby').hidden = false
  $('hud').hidden = true
  sfx.stop()
  refresh()
  hide()
}
function learn() {
  game?.pause()
  classroom(
    game?.match.boosts || save.queue,
    () => {
      hide()
      game?.resume()
    },
    !!game,
  )
}
function controls(exit: () => void) {
  const pairs = [
    ['W A S D', 'Move'],
    ['Mouse drag', 'Look around'],
    ['Space', 'Jump'],
    ['Shift or right click', 'Dash past tags'],
    ['Q', 'Quick turn'],
    ['E', 'Classroom'],
    ['← →', 'Turn camera'],
    ['Esc', 'Pause'],
  ]
  modal(
    'Controls',
    `
    <div class="keygrid">${pairs.map(([k, t]) => '<span><kbd>' + k + '</kbd>' + t + '</span>').join('')}</div>
    <p class="note">${mode === 'flag' ? 'Touch the red flag, then run back to blue base. Bring home two to win! Touch rivals on your half to tag them. If a teammate has the flag, guard them.' : 'Run through three gates and cross the finish line. Jump over blocks or steer around them. A zombie bump gives you another bounce!'}</p>
    <p>Step on the book pad or press E for a team boost.</p>
    ${button('exit', 'Got it', 'check', true)}`,
    exit,
    'wide',
  )
  on('exit', exit)
}
function settings(exit: () => void) {
  const prefs = {
    easy: 'Rookie mode',
    turn: 'Auto-turn with flag',
    quality: 'High detail',
    music: 'Music',
    voice: 'Announcer & reading',
    muted: 'Mute all sounds',
  }
  const fields = Object.keys(prefs) as (keyof typeof prefs)[]
  modal(
    'Settings',
    `
    <div class="toggles">${fields.map((key) => `<button id="s-${key}" aria-pressed="${save[key]}">${prefs[key]} <span>${save[key] ? 'On' : 'Off'}</span></button>`).join('')}</div>
    <p class="note">Rookie mode adds safe edges, slower rivals and a protected first flag run.</p>
    ${button('exit', 'Done', 'check', true)}`,
    exit,
  )
  on('exit', exit)
  for (const key of fields)
    on('s-' + key, () => {
      save[key] = !save[key]
      if (game) {
        game.match.easy = save.easy
        game.resize()
      }
      persist()
      refresh()
      sfx.unlock()
      sfx.sync()
      if (key === 'voice' && save.voice) sfx.say('welcome')
      settings(exit)
      $('s-' + key).focus({ preventScroll: true })
    })
}
function profile() {
  const unlocked = [0, 25, 60, 120]
  const colours = ['#ffcb13', '#89eb14', '#ff54bd', '#a470ff']
  const names = ['Sun', 'Lime', 'Berry', 'Grape']
  modal(
    'Lucian’s locker',
    `
    <div class="stats"><span>Level <b>${Math.floor(save.xp / 100) + 1}</b></span><span>${save.xp} XP</span><span><i class="art coin"></i> ${save.coins}</span></div>
    <p>Collect coins to unlock scarf colours.</p>
    <div class="scarves">${unlocked.map((cost, i) => `<button id="colour${i}" aria-pressed="${save.palette === i}" ${save.coins >= cost ? '' : 'disabled'}><i style="background:${colours[i]}">${save.palette === i ? icon('check') : ''}</i>${save.coins >= cost ? names[i] : cost + ' coins'}</button>`).join('')}</div>
    <p class="note">${save.rounds} games finished &nbsp; • &nbsp; ${Object.values(save.picks).reduce((a, b) => a + b, 0)} puzzles solved</p>
    <div class="row">${button('history', 'Practice log', 'book')}${button('exit', 'Done', 'check', true)}</div>`,
  )
  on('exit', hide)
  on('history', history)
  unlocked.forEach((_, i) =>
    on('colour' + i, () => {
      save.palette = i
      persist()
      profile()
    }),
  )
}
function history() {
  const log = save.log
    .slice(-12)
    .reverse()
    .map(({ id, help }) => {
      const q = questions.find((item) => item.id === id)
      const result = { solo: 'First try', retry: 'Retried', model: 'Example', hint: 'Hint' }[help]
      return q
        ? '<div><span>Y' +
            q.year +
            ' ' +
            q.subject +
            '</span><span>' +
            safe(q.topic) +
            '</span><b>' +
            result +
            '</b></div>'
        : ''
    })
  modal(
    'Practice log',
    `<p>Recent questions on this device</p>
    <div class="log">${log.join('') || 'Visit the classroom to start your log.'}</div>
    <p>What helped you work out your last answer?</p>
    ${button('exit', 'Locker', 'back')}`,
    profile,
    'wide',
  )
  on('exit', profile)
}
function pause() {
  if (!game?.live) return
  game.pause()
  sfx.stop()
  const resume = () => {
    hide()
    game?.resume()
  }
  function menu() {
    modal(
      'Game paused',
      `
      <div class="stack">
        ${button('resume', 'Resume', 'play', true)}
        ${button('lesson', 'Classroom', 'book')}
        ${button('help', 'Controls', 'keyboard')}
        ${button('options', 'Settings', 'settings')}
        ${button('quit', 'Leave game', 'home')}
      </div>`,
      resume,
    )
    on('resume', resume)
    on('lesson', learn)
    on('help', () => controls(menu))
    on('options', () => settings(menu))
    on('quit', () => {
      modal(
        'Leave this round?',
        `<p>You keep your puzzle rewards. Round coins count at the finish.</p><div class="row">${button('leave', 'Leave', 'home')}${button('stay', 'Stay', 'play', true)}</div>`,
        menu,
      )
      on('leave', lobby)
      on('stay', resume)
    })
  }
  menu()
}
function finish() {
  const m = game!.match,
    win = mode === 'run' || m.blue === 2
  const cleanRun = mode === 'run' && m.caught === 0
  const best = mode === 'run' && (!save.best || m.elapsed < save.best)
  if (best) save.best = m.elapsed
  const coins = 10 + m.coins + m.tags * 2 + m.player.score * 5 + (cleanRun ? 5 : 0)
  save.queue = { ...m.boosts }
  save.coins += coins
  save.xp += 35
  save.rounds++
  persist()
  sfx.say('victory')
  const result = mode === 'run' ? 'Finish line!' : win ? 'Blue Team wins!' : 'Good game, Blue!'
  const line =
    mode === 'run'
      ? 'Pip high-fives you at the finish. All three gates cleared!'
      : win
        ? 'Blue flags fly over the castle. “We did it!” cheers Pip.'
        : 'Red got there first. Pip saves you a spot for the rematch.'
  modal(
    result,
    `
    <div class="stats">${mode === 'run' ? '<span>140 metres</span><span>' + m.elapsed.toFixed(1) + ' sec</span>' : '<span>Blue ' + m.blue + ' – ' + m.red + ' Red</span><span>' + m.tags + (m.tags === 1 ? ' tag' : ' tags') + '</span><span>' + m.player.score + (m.player.score === 1 ? ' flag' : ' flags') + '</span>'}</div>
    <p>${line}</p>
    ${mode === 'run' ? '<p class="note">' + (best ? 'New best!' : 'Best time • ' + save.best.toFixed(1) + ' sec') + (cleanRun ? ' &nbsp; • &nbsp; No bumps! +5 coins' : '') + '</p>' : ''}
    <p class="prize"><i class="art coin"></i>+${coins} &nbsp; • &nbsp; +35 XP</p>
    <div class="row">${button('home', 'Lobby', 'home')}${button('again', 'Play again', 'replay', true)}</div>`,
    lobby,
    'finish',
  )
  on('home', lobby)
  on('again', start)
  if (win && !matchMedia('(prefers-reduced-motion: reduce)').matches) {
    for (let i = 0; i < 58; i++) {
      const confetti = document.createElement('i')
      confetti.className = 'confetti'
      confetti.style.cssText =
        'left:' +
        Math.random() * 100 +
        '%;background:' +
        ['#ffdc03', '#28e3ff', '#ff5060', '#5bff8e'][i % 4] +
        ';animation-delay:' +
        Math.random() +
        's'
      $('veil').append(confetti)
      setTimeout(() => confetti.remove(), 3000)
    }
  }
}
function select(m: Mode) {
  mode = m
  for (const which of ['flag', 'run']) {
    $(which).setAttribute('aria-pressed', String(m === which))
    $(which).classList.toggle('selected', m === which)
  }
  if (!welcomed) {
    welcomed = true
    sfx.say('welcome')
  }
}
function start() {
  game?.destroy()
  game = undefined
  hide()
  try {
    game = new Game(mode, finish, learn)
    $('lobby').hidden = true
    $('hud').hidden = false
    $('game').focus()
    sfx.say(mode)
    persist()
  } catch (error) {
    console.error(error)
    lobby()
    modal(
      '3D could not start',
      '<p>Try a desktop browser with WebGL 2 and hardware acceleration enabled. You can still play the classroom puzzles.</p>' +
        button('lesson', 'Classroom', 'book'),
    )
    on('lesson', learn)
  }
}

document.addEventListener(
  'pointerdown',
  (e) => {
    sfx.unlock()
    if ((e.target as Element).closest('button')) sfx.fx('click')
  },
  true,
)
on('flag', () => select('flag'))
on('run', () => select('run'))
on('play', start)
on('controls', () => controls(hide))
on('settings', () => settings(hide))
on('sound', () => {
  save.muted = !save.muted
  sfx.unlock()
  sfx.sync()
  refresh()
  persist()
})
on('profile', profile)
on('wallet', profile)
on('classroom', learn)
on('pause', pause)
on('learn', learn)
window.addEventListener('keydown', (e) => {
  if (e.ctrlKey || e.altKey || e.metaKey || e.repeat) return
  sfx.unlock()
  if (open()) {
    if (e.code === 'Escape') {
      e.preventDefault()
      dismiss()
    } else if (!(e.target instanceof HTMLSelectElement) && /^[123]$/.test(e.key))
      $('a' + (Number(e.key) - 1))?.click()
    return
  }
  if (e.code === 'KeyE') {
    learn()
    return
  }
  if (!game) {
    if (e.code === 'Enter' && document.activeElement === document.body) start()
    if (e.code === 'ArrowDown' || e.code === 'ArrowUp') select(mode === 'flag' ? 'run' : 'flag')
    return
  }
  if (e.code === 'Escape' || e.code === 'KeyP') {
    pause()
    return
  }
  if (e.code === 'Space' || e.code.startsWith('Arrow')) e.preventDefault()
  game.key(e.code, true)
})
window.addEventListener('keyup', (e) => game?.key(e.code, false))
for (const event of ['pointerdown', 'pointermove', 'pointerup', 'pointercancel']) {
  $('game').addEventListener(event, (e) => game?.pointer(e as PointerEvent))
}
$('game').oncontextmenu = (e) => e.preventDefault()
window.addEventListener('resize', () => game?.resize())
window.addEventListener('blur', pause)
document.addEventListener('visibilitychange', () => {
  if (document.hidden) pause()
})
// A round holds its boosts in the match. Store them if the page closes, but leave
// the live queue alone because the browser can bring this same round back.
window.addEventListener('pagehide', () => {
  if (!game) return
  const queue = save.queue
  save.queue = { ...game.match.boosts }
  persist()
  save.queue = queue
})
refresh()
