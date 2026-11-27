<template>
  <div class="kiosk-diegoexito">
    <div class="kiosk-stage">
      <header class="kiosk-brand">
        <img src="/logo.png" alt="Diego Éxito" class="kiosk-logo" />
        <div class="kiosk-brand-text">
          <div class="kiosk-brand-name">DIEGO ÉXITO</div>
          <div class="kiosk-brand-sub">Sección Carnes</div>
        </div>
      </header>

      <section class="kiosk-stats">
        <article class="stat-tile">
          <span class="stat-label">Turno actual</span>
          <strong class="stat-value">{{ currentTurn }}</strong>
        </article>
        <article class="stat-tile">
          <span class="stat-label">Último emitido</span>
          <strong class="stat-value">{{ lastIssued }}</strong>
        </article>
        <article class="stat-tile">
          <span class="stat-label">En espera</span>
          <strong class="stat-value">{{ queueLength }}</strong>
        </article>
      </section>

      <section v-if="ticket" class="kiosk-result">
        <p class="result-kicker">Tu turno es</p>
        <div class="result-number">{{ ticket }}</div>
        <p class="result-note">Recoge tu boleta y espera el llamado en la pantalla.</p>
      </section>

      <section v-else class="kiosk-action">
        <button
          class="cta-btn-kiosk"
          type="button"
          :disabled="loading"
          @click="takeTicket"
        >
          <template v-if="!loading">
            <i class="bi bi-person-plus-fill"></i>
            <span>TOMAR TURNO</span>
          </template>
          <template v-else>
            <span class="spinner-border" role="status" aria-hidden="true"></span>
            <span>Generando…</span>
          </template>
        </button>
      </section>

      <footer class="kiosk-foot">
        <span class="live-dot"></span>
        Siempre Contigo
      </footer>
    </div>

    <div id="ticket-print" aria-hidden="true">
      <div class="tp-wrapper">
        <div class="tp-header">
          <img src="/logo.png" alt="Diego Éxito" class="tp-logo-img">
          <div class="tp-brand-wrapper">
            <div class="tp-brand">DIEGO ÉXITO</div>
            <div class="tp-sub">Sección Carnes</div>
          </div>
        </div>

        <div class="tp-sep">--------------------------------</div>

        <div class="tp-field">TURNO</div>
        <div class="tp-code">{{ ticket || '—' }}</div>

        <div class="tp-sep">--------------------------------</div>

        <div class="tp-row">
          <span>Fecha</span>
          <span>{{ printedAt }}</span>
        </div>
        <div class="tp-row">
          <span>En cola</span>
          <span>{{ queueLength }}</span>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import store, { socket } from '../store'
import Swal from 'sweetalert2'
import { computed, ref, watch, nextTick, onBeforeUnmount } from 'vue'

const LOCK_MS = 3000
const SHOW_MS = 6000
const CONFIRM_MS = 5000

const ticket = ref(null)
const loading = ref(false)
const printedAt = ref('')

let resetTimer = null
let unlockTimer = null
let stopWait = null

const queueLength = computed(() =>
  Array.isArray(store.state.queue) ? store.state.queue.length : 0
)

const currentTurn = computed(() => store.state.current || '—')

const lastIssued = computed(() => {
  const n = Number(store.state.lastIssued || 0)
  return n ? formatIssued(n) : '—'
})

function formatIssued(n) {
  const num = String(n).padStart(3, '0')
  const prefix = store.state.prefix
  return prefix ? `${prefix}-${num}` : num
}

function beep() {
  try {
    const ctx = new (window.AudioContext || window.webkitAudioContext)()
    const o = ctx.createOscillator()
    const g = ctx.createGain()
    o.type = 'sine'
    o.frequency.value = 880
    o.connect(g)
    g.connect(ctx.destination)
    g.gain.setValueAtTime(0.0001, ctx.currentTime)
    g.gain.exponentialRampToValueAtTime(0.2, ctx.currentTime + 0.02)
    o.start()
    setTimeout(() => {
      g.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + 0.15)
      setTimeout(() => { o.stop(); ctx.close() }, 180)
    }, 120)
  } catch {}
}

function waitForIssue(previous) {
  return new Promise((resolve, reject) => {
    const current = Number(store.state.lastIssued || 0)
    if (current > previous) {
      resolve(current)
      return
    }
    const timer = setTimeout(() => {
      stopWait?.()
      stopWait = null
      reject(new Error('timeout'))
    }, CONFIRM_MS)
    stopWait = watch(() => store.state.lastIssued, (value) => {
      const next = Number(value || 0)
      if (next > previous) {
        clearTimeout(timer)
        stopWait?.()
        stopWait = null
        resolve(next)
      }
    })
  })
}

function clearTimers() {
  if (resetTimer) {
    clearTimeout(resetTimer)
    resetTimer = null
  }
  if (unlockTimer) {
    clearTimeout(unlockTimer)
    unlockTimer = null
  }
}

function holdLock(startedAt) {
  const wait = Math.max(0, LOCK_MS - (Date.now() - startedAt))
  unlockTimer = setTimeout(() => {
    loading.value = false
    unlockTimer = null
  }, wait)
}

async function takeTicket() {
  if (loading.value || ticket.value) return
  const startedAt = Date.now()
  loading.value = true

  if (!socket.connected) {
    holdLock(startedAt)
    Swal.fire('Sin conexión', 'No se pudo comunicar con el servidor. Intenta de nuevo.', 'error')
    return
  }

  const previous = Number(store.state.lastIssued || 0)

  try {
    store.issueTicket()
    const confirmed = await waitForIssue(previous)
    ticket.value = formatIssued(confirmed)
    beep()

    const now = new Date()
    printedAt.value = now.toLocaleString('es-CO', {
      year: 'numeric', month: '2-digit', day: '2-digit',
      hour: '2-digit', minute: '2-digit'
    })

    await nextTick()
    setTimeout(() => { window.print() }, 100)

    resetTimer = setTimeout(() => {
      ticket.value = null
      loading.value = false
      resetTimer = null
    }, SHOW_MS)
  } catch (error) {
    console.error(error)
    holdLock(startedAt)
    Swal.fire('Error', 'No se pudo confirmar el turno. No se imprimió la boleta.', 'error')
  }
}

onBeforeUnmount(() => {
  clearTimers()
  stopWait?.()
  stopWait = null
})
</script>

<style scoped>
.kiosk-diegoexito {
  --diego-red: #C41E3A;
  --diego-red-dark: #A61729;
  --diego-blue: #1E40AF;
  --diego-blue-dark: #1D4ED8;
  --diego-cream: #FEF7ED;

  height: 100dvh;
  max-height: 100dvh;
  overflow: hidden;
  color: #fff;
  background: radial-gradient(ellipse at top, var(--diego-red) 0%, var(--diego-red-dark) 42%, #8B0000 100%);
}

.kiosk-stage {
  height: 100%;
  width: min(1100px, 96vw);
  margin: 0 auto;
  padding: clamp(.6rem, 1.6vh, 1.2rem) 0;
  display: flex;
  flex-direction: column;
  gap: clamp(.6rem, 1.4vh, 1rem);
  min-height: 0;
}

.kiosk-brand {
  flex: 0 0 auto;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 1rem;
  background: rgba(255, 255, 255, .96);
  color: var(--diego-red);
  border-radius: 22px;
  padding: clamp(.7rem, 1.6vh, 1.1rem) 1.25rem;
  box-shadow: 0 12px 32px rgba(0, 0, 0, .18);
}

.kiosk-logo {
  width: clamp(72px, 12vh, 108px);
  height: auto;
  object-fit: contain;
}

.kiosk-brand-name {
  font-weight: 900;
  letter-spacing: .06em;
  font-size: clamp(1.8rem, 4vh, 2.8rem);
  line-height: 1;
}

.kiosk-brand-sub {
  margin-top: .25rem;
  font-weight: 800;
  letter-spacing: .08em;
  text-transform: uppercase;
  color: var(--diego-blue);
  font-size: clamp(1rem, 2.2vh, 1.35rem);
}

.kiosk-stats {
  flex: 0 0 auto;
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: .75rem;
}

.stat-tile {
  background: rgba(255, 255, 255, .96);
  color: #1f2937;
  border-radius: 18px;
  padding: clamp(.7rem, 1.5vh, 1rem) .8rem;
  text-align: center;
  box-shadow: 0 8px 22px rgba(0, 0, 0, .12);
}

.stat-label {
  display: block;
  font-size: clamp(.85rem, 1.6vh, 1.05rem);
  font-weight: 700;
  color: #6b7280;
  letter-spacing: .02em;
}

.stat-value {
  display: block;
  margin-top: .15rem;
  font-size: clamp(1.8rem, 4.2vh, 2.8rem);
  line-height: 1.05;
  color: var(--diego-red);
}

.kiosk-action,
.kiosk-result {
  flex: 1 1 auto;
  min-height: 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  background: rgba(255, 255, 255, .97);
  border-radius: 24px;
  padding: clamp(1rem, 2vh, 1.5rem);
  box-shadow: 0 16px 40px rgba(0, 0, 0, .16);
}

.cta-btn-kiosk {
  width: min(100%, 760px);
  min-height: clamp(160px, 32vh, 280px);
  border: 0;
  border-radius: 28px;
  color: #fff;
  background: linear-gradient(135deg, var(--diego-red), var(--diego-blue));
  font-size: clamp(2.4rem, 6vh, 4.2rem);
  font-weight: 900;
  letter-spacing: .08em;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 1rem;
  box-shadow: 0 18px 40px rgba(196, 30, 58, .35);
  touch-action: manipulation;
}

.cta-btn-kiosk i { font-size: 1.15em; }

.cta-btn-kiosk:disabled {
  opacity: .72;
  cursor: not-allowed;
}

.cta-btn-kiosk:not(:disabled):active {
  transform: scale(.985);
}

.result-kicker {
  margin: 0;
  font-size: clamp(1.4rem, 3vh, 2rem);
  font-weight: 800;
  letter-spacing: .08em;
  text-transform: uppercase;
  color: var(--diego-blue);
}

.result-number {
  margin-top: .2rem;
  font-family: 'Arial Black', Arial, sans-serif;
  font-weight: 900;
  font-size: clamp(6rem, 18vh, 11rem);
  line-height: .9;
  color: var(--diego-red);
}

.result-note {
  margin: .8rem 0 0;
  font-size: clamp(1.05rem, 2.2vh, 1.4rem);
  font-weight: 700;
  color: #4b5563;
  text-align: center;
}

.kiosk-foot {
  flex: 0 0 auto;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: .55rem;
  background: linear-gradient(135deg, var(--diego-blue), var(--diego-blue-dark));
  border-radius: 16px;
  padding: .75rem 1rem;
  font-weight: 800;
  font-size: clamp(1rem, 2vh, 1.25rem);
}

.live-dot {
  width: 12px;
  height: 12px;
  border-radius: 50%;
  background: #10b981;
  box-shadow: 0 0 12px rgba(16, 185, 129, .8);
}

#ticket-print { display: none; }

@media print {
  @page { size: 80mm auto; margin: 0; }

  body * { visibility: hidden; }
  #ticket-print, #ticket-print * { visibility: visible; }

  #ticket-print {
    display: block !important;
    position: absolute;
    left: 0;
    top: 0;
    width: 80mm;
    -webkit-print-color-adjust: exact;
    print-color-adjust: exact;
  }

  #ticket-print .tp-logo-img {
    -webkit-print-color-adjust: exact !important;
    print-color-adjust: exact !important;
  }
}

#ticket-print .tp-wrapper {
  width: 72mm;
  margin: 0 auto;
  padding: 6mm 0;
  font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, "Liberation Mono", monospace;
  font-size: 12px;
  color: #000;
}
#ticket-print .tp-header {
  display: flex;
  align-items: center;
  gap: 3mm;
  margin-bottom: 4mm;
}
#ticket-print .tp-logo-img {
  max-width: 20mm;
  max-height: 15mm;
  width: auto;
  height: auto;
  object-fit: contain;
  flex-shrink: 0;
}
#ticket-print .tp-brand-wrapper { flex: 1; }
#ticket-print .tp-brand {
  font-weight: 900;
  font-size: 16px;
  letter-spacing: 1px;
  line-height: 1.2;
  margin: 0;
}
#ticket-print .tp-sub {
  font-weight: 700;
  font-size: 11px;
  margin-top: 1mm;
}
#ticket-print .tp-sep { text-align: center; margin: 6px 0; }
#ticket-print .tp-field { text-align: center; margin-top: 6px; font-weight: 700; }
#ticket-print .tp-code {
  text-align: center;
  font-weight: 900;
  font-size: 50px;
  margin: 6px 0 4px;
}
#ticket-print .tp-row {
  display: flex;
  justify-content: space-between;
  padding: 2px 0;
  margin: 0 2mm;
}

@media (max-width: 720px) {
  .kiosk-stats { grid-template-columns: 1fr; }
}

@media (prefers-reduced-motion: reduce) {
  .cta-btn-kiosk:active { transform: none; }
}
</style>
