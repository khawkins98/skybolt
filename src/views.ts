import {
  createElement,
  Check,
  Play,
  BookOpen,
  Settings,
  Keyboard,
  Volume2,
  VolumeX,
  Pause,
  X,
  ArrowLeft,
  Shield,
  ChevronsUp,
  Zap,
  Flag,
  Lightbulb,
  Star,
  GraduationCap,
  Trophy,
  House,
  RotateCcw,
  ChevronRight,
  Mouse,
  Users,
  Headphones,
  ArrowRight,
} from 'lucide'
import type { Buff } from './match'
import { audio } from './sound'
import type { Question, Subject } from './questions'
import { emptyBoosts } from './match'

const icons = {
  check: Check,
  play: Play,
  book: BookOpen,
  settings: Settings,
  keyboard: Keyboard,
  pause: Pause,
  close: X,
  sound: Volume2,
  mute: VolumeX,
  back: ArrowLeft,
  shield: Shield,
  jump: ChevronsUp,
  speed: Zap,
  flag: Flag,
  hint: Lightbulb,
  star: Star,
  cap: GraduationCap,
  trophy: Trophy,
  home: House,
  replay: RotateCcw,
  next: ChevronRight,
  mouse: Mouse,
  team: Users,
  hear: Headphones,
  go: ArrowRight,
}
export type Icon = keyof typeof icons
export const icon = (name: Icon) => createElement(icons[name], { 'aria-hidden': 'true' }).outerHTML
document
  .querySelectorAll<HTMLElement>('[data-icon]')
  .forEach((i) => i.replaceWith(createElement(icons[i.dataset.icon as Icon], { 'aria-hidden': 'true' })))
export const $ = (id: string) => document.getElementById(id)!
export const on = (id: string, fn: () => void) => ($(id).onclick = fn)
export const label = (id: string, text: string | number) => {
  if ($(id).textContent !== String(text)) $(id).textContent = String(text)
}
export type Attempt = { id: string; help: 'model' | 'hint' | 'retry' | 'solo' }
const defaults = {
  best: 0,
  coins: 0,
  xp: 0,
  rounds: 0,
  year: 3 as Question['year'],
  easy: true,
  voice: true,
  music: true,
  muted: false,
  quality: true,
  turn: true,
  log: [] as Attempt[],
  queue: emptyBoosts(),
  picks: {} as Record<string, number>,
  palette: 0,
}
const key = 'skybolt-v1'
export const save: typeof defaults = (() => {
  try {
    return { ...defaults, ...JSON.parse(localStorage.getItem(key) ?? '{}') }
  } catch {
    return defaults
  }
})()
export function persist() {
  try {
    localStorage.setItem(key, JSON.stringify(save))
  } catch {
    /* Session progress still works with storage disabled. */
  }
}
// Another tab may have saved since this one loaded, so change only the boosts.
export function keepBoosts(held: typeof save.queue) {
  try {
    const stored = JSON.parse(localStorage.getItem(key) ?? 'null')
    if (!stored) return
    const queue = { ...emptyBoosts(), ...stored.queue }
    for (const buff of buffs) queue[buff] = Math.max(queue[buff], held[buff])
    localStorage.setItem(key, JSON.stringify({ ...stored, queue }))
  } catch {
    /* Session progress still works with storage disabled. */
  }
}
export const sfx = audio(save)
export const subject: Record<Buff, Subject> = { speed: 'Maths', shield: 'English', jump: 'Science' }
export const power: Record<Buff, string> = { speed: 'Speed', shield: 'Shield', jump: 'Super jump' }
export const buffs = Object.keys(subject) as Buff[]
export function refresh() {
  label('total', save.coins)
  label('level', 1 + Math.floor(save.xp / 100))
  $('xp').style.width = (save.xp % 100) + '%'
  const count = Object.values(save.queue).filter(Boolean).length
  label('ready', count ? '+' + count : '')
  $('sound').innerHTML = icon(save.muted ? 'mute' : 'sound')
  $('sound').ariaLabel = save.muted ? 'Enable sound' : 'Mute all sound'
}
export function hide() {
  $('veil').hidden = true
  $('panel').replaceChildren()
  $('lobby').inert = false
  $('hud').inert = false
  sfx.duck(false)
}
export let dismiss = hide
export function modal(title: string, html: string, exit: () => void = hide, kind = '') {
  sfx.duck(true)
  dismiss = exit
  $('veil').hidden = false
  $('lobby').inert = true
  $('hud').inert = true
  $('panel').className = kind
  $('panel').innerHTML =
    '<button class="close" id="close" aria-label="Close">' +
    icon('close') +
    '</button><h2 id="heading" tabindex="-1">' +
    title +
    '</h2>' +
    html
  $('panel').scrollTop = 0
  // Space also jumps. A focused button would let a held jump close a panel that
  // opens during play, such as the results or the classroom.
  $('heading').focus({ preventScroll: true })
  on('close', () => dismiss())
}
export const button = (id: string, title: string, name?: Icon, main = false) =>
  '<button class="' +
  (main ? 'primary' : 'panelbtn') +
  '" id="' +
  id +
  '">' +
  (name ? icon(name) : '') +
  title +
  '</button>'
