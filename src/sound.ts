import type { Question } from './questions'

const narration: Record<string, { prompt: string; url: string }> = import.meta.env.QUESTION_NARRATION

const lessons: Record<string, string> = import.meta.env.LESSON_NARRATION

export function questionRecording(question: Question) {
  const clip = narration[question.id]
  return clip?.prompt === question.prompt ? clip.url : undefined
}

const paths = {
  music: './audio/music.mp3',
  welcome: './audio/welcome.mp3',
  score: './audio/score.mp3',
  flag: './audio/flag.mp3',
  run: './audio/run.mp3',
  grab: './audio/grab.mp3',
  checkpoint: './audio/checkpoint.mp3',
  victory: './audio/victory.mp3',
  classroom: './audio/classroom.mp3',
  speed: './audio/speed.mp3',
  shield: './audio/shield.mp3',
  jump: './audio/jump.mp3',
  retry: './audio/retry.mp3',
}
type Line = Exclude<keyof typeof paths, 'music'>
export type AudioPrefs = { muted: boolean; voice: boolean; music: boolean }
export function audio(prefs: AudioPrefs) {
  let context: AudioContext | undefined
  const music = new Audio(paths.music),
    vo = new Audio()
  music.loop = true
  let started = false,
    quiet = false
  function sync() {
    if (!started || prefs.muted || !prefs.music || document.hidden) music.pause()
    else if (music.paused) void music.play().catch(() => {})
    music.volume = quiet ? 0.1 : 0.28
    vo.volume = prefs.muted || !prefs.voice ? 0 : 0.95
    if (!vo.volume || document.hidden) stop()
  }
  function unlock() {
    if (prefs.muted) return
    if (!context && window.AudioContext) context = new AudioContext()
    if (context?.state === 'suspended') void context.resume()
    if (!started) {
      started = true
      sync()
    }
  }
  // A late play() rejection or speech callback must not restart an abandoned question.
  let session = 0
  function stop() {
    session++
    vo.onended = null
    vo.pause()
    window.speechSynthesis?.cancel()
  }
  function playRecording(src: string) {
    if (prefs.muted || !prefs.voice || document.hidden) return
    stop()
    vo.src = src
    void vo.play().catch(() => {})
  }
  function say(line: Line) {
    playRecording(paths[line])
  }
  function canSpeak(parts: string[]) {
    return Boolean(window.speechSynthesis) || parts.every((text) => Object.hasOwn(lessons, text))
  }
  function speak(parts: string[]) {
    stop()
    const active = session
    const cancelled = () => active !== session || prefs.muted || !prefs.voice || document.hidden
    let index = 0
    function next(): void {
      if (cancelled() || index === parts.length) return
      const text = parts[index++]
      if (!Object.hasOwn(lessons, text)) return fallback(text)
      vo.src = lessons[text]
      vo.onended = next
      void vo.play().catch(() => fallback(text))
    }
    function fallback(text: string): void {
      if (cancelled()) return
      vo.onended = null
      if (!window.speechSynthesis) return next()
      const utterance = new SpeechSynthesisUtterance(
        text
          .replaceAll('×', ' times ')
          .replaceAll('÷', ' divided by ')
          .replaceAll('___', ' blank ')
          .replaceAll('−', ' minus '),
      )
      utterance.lang = 'en-GB'
      utterance.rate = 0.88
      const local = window.speechSynthesis.getVoices().find((v) => v.localService && v.lang === 'en-GB')
      if (local) utterance.voice = local
      utterance.onend = next
      utterance.onerror = next
      window.speechSynthesis.speak(utterance)
    }
    next()
  }
  const sounds = {
    click: [510, 640, 0.06],
    dash: [1200, 80, 0.22],
    star: [955, 1820, 0.15],
    tag: [351, 1040, 0.1],
    jumpFX: [300, 700, 0.19],
    splash: [200, 440, 0.32],
    ok: [740, 1480, 0.21],
    retry: [400, 300, 0.12],
  }
  function fx(key: keyof typeof sounds) {
    if (prefs.muted || !context) return
    const [start, end, len] = sounds[key]
    const osc = context.createOscillator(),
      gain = context.createGain(),
      t = context.currentTime
    osc.type = key === 'dash' ? 'triangle' : 'sine'
    osc.frequency.setValueAtTime(start, t)
    osc.frequency.exponentialRampToValueAtTime(end, t + len)
    gain.gain.setValueAtTime(0.0001, t)
    gain.gain.exponentialRampToValueAtTime(0.09, t + 0.008)
    gain.gain.exponentialRampToValueAtTime(0.0001, t + len)
    osc.connect(gain)
    gain.connect(context.destination)
    osc.start(t)
    osc.stop(t + len)
  }
  document.addEventListener('visibilitychange', sync)
  return {
    sync,
    unlock,
    stop,
    say,
    playRecording,
    canSpeak,
    speak,
    fx,
    duck(v: boolean) {
      quiet = v
      sync()
    },
  }
}
