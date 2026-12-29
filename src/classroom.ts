import './practice.css'
import { nextQuestion } from './practice'
import { questions } from './questions'
import { questionRecording } from './sound'
import type { Buff } from './match'
import {
  save,
  sfx,
  modal,
  persist,
  power,
  subject,
  icon,
  on,
  refresh,
  buffs,
  $,
  button,
  type Attempt,
} from './views'

const effect = { speed: 'Run faster together', shield: 'Block tags and bumps', jump: 'Leap over rivals' }
export const duration = { speed: 22, shield: 18, jump: 25 }
const safe = (str: string) => str.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;')
const numbers = ['1', '2', '3']
function shuffle() {
  const order = [0, 1, 2]
  for (let n = 2; n > 0; n--) {
    const j = Math.floor(Math.random() * (n + 1))
    ;[order[n], order[j]] = [order[j], order[n]]
  }
  return order
}
type Task = { order: number[]; miss: Set<number>; help: Attempt['help']; show: 'model' | 'hint' | null }
const pending = new Map<string, Task>()
const focusTopics = new Map<string, string>()
export function classroom(boosts: Record<Buff, number>, exit: () => void, inGame: boolean) {
  const leave = () => {
    sfx.stop()
    exit()
  }
  const back = inGame ? 'Resume game' : 'Back to lobby'
  sfx.say('classroom')
  function choose() {
    modal(
      'Classroom',
      `
      <p>${inGame ? 'Game paused. ' : ''}Solve a puzzle to power up Blue Team!</p>
      <div class="seg" role="group" aria-label="Question level">
        ${[3, 4].map((y) => '<button id="year' + y + '" aria-pressed="' + (y === save.year) + '">Year ' + y + '</button>').join('')}
      </div>
      <div class="subjects">${buffs
        .map(
          (k) => `
        <button id="pick-${k}" class="subject ${k}">
          <span class="symbol">${icon(k)}</span>
          <strong>${subject[k]}</strong>
          <span>${power[k]}</span>
          <small>${effect[k]}</small>
          <b>${boosts[k] > 0 ? Math.ceil(boosts[k]) + 's • +' : '+'}${duration[k]} sec</b>
        </button>`,
        )
        .join('')}</div>
      <div class="row">${button('exit', back, 'back')}</div>`,
      leave,
      'wide',
    )
    for (const y of [3, 4] as const)
      on('year' + y, () => {
        save.year = y
        persist()
        choose()
      })
    for (const k of buffs)
      on('pick-' + k, () => {
        sfx.stop()
        ask(k)
      })
    on('exit', leave)
  }
  function ask(k: Buff, opening = true) {
    const bank = questions.filter((q) => q.subject === subject[k] && q.year === save.year)
    const key = k + save.year
    const n = save.picks[key] || 0
    const topic = focusTopics.get(key) || ''
    const topics = [...new Set(bank.map((q) => q.topic))]
    const q = nextQuestion(bank, save.log, topic)
    let task = pending.get(q.id)
    if (!task) {
      task = { order: shuffle(), miss: new Set(), help: 'solo', show: null }
      pending.set(q.id, task)
    }
    const { order, miss, show } = task
    const next = () => {
      sfx.stop()
      choose()
    }
    const voice = !save.muted && save.voice
    const recording = voice ? questionRecording(q) : undefined
    const canSpeak = voice && Boolean(window.speechSynthesis)
    // Keep misspellings out of the system reader. Follow the visible numbering,
    // even when a rejected choice is no longer available.
    const spellings = q.id.startsWith('e4-spell-')
    const extra = [
      show === 'model' ? q.example : show ? q.hint : '',
      ...order.map((idx, slot) =>
        miss.has(idx) || spellings ? '' : 'Choice ' + (slot + 1) + '. ' + q.choices[idx],
      ),
    ].filter(Boolean)
    const extraLabel = !show ? 'Choices' : spellings ? 'Read clue' : 'Clue + choices'
    modal(
      icon(k) + subject[k],
      `
      <p class="topic">
        <span>Year ${save.year}</span>
        <select id="topic" aria-label="Change practice topic">
          <option value="">Auto${topic ? '' : ' · ' + safe(q.topic)}</option>
          ${topics.map((t) => `<option ${t === topic ? 'selected' : ''}>${safe(t)}</option>`).join('')}
        </select>
        <span>Team ${power[k]}</span>
      </p>
      <div class="prompt">${safe(q.prompt)}</div>
      <div class="options">${order.map((idx, i) => `<button class="answer" id="a${i}" ${miss.has(idx) ? 'disabled' : ''}><kbd>${numbers[i]}</kbd><span>${safe(q.choices[idx])}</span></button>`).join('')}</div>
      ${show ? `<p class="hint" role="status"><b>${show === 'model' ? 'Try this example. ' : miss.size ? 'Try again. ' : 'Hint. '}</b>${safe(show === 'model' ? q.example : q.hint)}</p>` : ''}
      <div class="row smallbtns">
        ${button('change', 'Back', 'back')}
        ${recording || canSpeak ? button('read', recording ? 'Question' : 'Listen', 'sound') : ''}
        ${recording && canSpeak && extra.length ? button('read-more', extraLabel, 'hear') : ''}
        ${button('model', 'Example', 'book')}
        ${button('hint', 'Hint', 'hint')}
      </div>`,
      leave,
      'quiz ' + k,
    )
    $('topic').onchange = (event) => {
      sfx.stop()
      focusTopics.set(key, (event.target as HTMLSelectElement).value)
      ask(k)
      $('topic').focus({ preventScroll: true })
    }
    on('change', next)
    const read = (parts: string[]) =>
      sfx.speak(
        parts
          .join('. ')
          .replaceAll('×', ' times ')
          .replaceAll('÷', ' divided by ')
          .replaceAll('___', ' blank ')
          .replaceAll('−', ' minus '),
      )
    if (recording) {
      if (opening) sfx.playRecording(recording)
      on('read', () => sfx.playRecording(recording))
      if (canSpeak && extra.length) on('read-more', () => read(extra))
    } else if (canSpeak) {
      on('read', () => read([q.prompt, ...extra]))
    }
    for (const h of ['model', 'hint'] as const)
      on(h, () => {
        sfx.stop()
        task.show = task.show === h ? null : h
        if (task.help === 'solo' || task.help === 'model') task.help = h
        ask(k, false)
      })
    order.forEach((idx, i) =>
      on('a' + i, () => {
        if (miss.has(idx)) return
        sfx.stop()
        if (q.correct !== idx) {
          miss.add(idx)
          task.help = 'retry'
          task.show = miss.size === 1 ? 'hint' : 'model'
          sfx.fx('retry')
          if (miss.size === 1) sfx.say('retry')
          ask(k, false)
          return
        }
        pending.delete(q.id)
        save.picks[key] = n + 1
        save.log.push({ id: q.id, help: task.help })
        if (save.log.length > 600) save.log.shift()
        save.coins += 5
        save.xp += 20
        boosts[k] += duration[k]
        persist()
        refresh()
        sfx.fx('ok')
        sfx.say(k)
        modal(
          'Team boost ready!',
          `
        <div class="symbol big">${icon(k)}</div>
        <h3>${power[k]} &nbsp; +${duration[k]}s</h3>
        <p class="why"><strong>${safe(q.choices[q.correct])}</strong> &nbsp; ${safe(q.why)}</p>
        <p class="prize"><i class="art coin"></i> +5 &nbsp; • &nbsp; +20 XP</p>
        <div class="row">${button('another', 'One more', 'replay')}${button('continue', back, 'play', true)}</div>`,
          exit,
          'earned ' + k,
        )
        on('another', () => {
          sfx.stop()
          ask(k)
        })
        on('continue', exit)
      }),
    )
  }
  choose()
}
