const DIGITS = ['cero', 'uno', 'dos', 'tres', 'cuatro', 'cinco', 'seis', 'siete', 'ocho', 'nueve']

function spokenNumber(turnNumber) {
  return String(turnNumber)
    .trim()
    .split('')
    .map((ch) => (ch >= '0' && ch <= '9' ? DIGITS[Number(ch)] : ch === '-' ? '' : ch))
    .filter(Boolean)
    .join(' ')
}

export function speakTurn(turnNumber) {
  const spoken = spokenNumber(turnNumber)
  if (!spoken || spoken === '---') return false
  if (!('speechSynthesis' in window)) return false

  const synth = window.speechSynthesis
  const message = `Turno ${spoken}. Por favor acérquese a la sección de carnes`
  const pickVoice = () => synth.getVoices().find((voice) => (voice.lang || '').toLowerCase().startsWith('es'))

  const say = () => {
    try { synth.cancel() } catch {}
    setTimeout(() => {
      const utterance = new SpeechSynthesisUtterance(message)
      const voice = pickVoice()
      if (voice) utterance.voice = voice
      else utterance.lang = 'es-ES'
      utterance.rate = 0.92
      utterance.pitch = 1
      utterance.volume = 1
      window.__digiturnoUtterance = utterance
      try { synth.resume() } catch {}
      synth.speak(utterance)
    }, 120)
  }

  if (synth.getVoices().length) say()
  else synth.onvoiceschanged = () => {
    synth.onvoiceschanged = null
    say()
  }
  return true
}
