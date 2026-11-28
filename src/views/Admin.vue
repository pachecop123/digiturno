<template>
  <div class="admin-tablet">
    <div class="card card-modern shadow-soft admin-card">
      <div class="card-header admin-head">
        <div class="d-flex align-items-center gap-2">
          <div class="head-icon">
            <i class="bi bi-speedometer2"></i>
          </div>
          <div>
            <h1 class="h4 mb-0">Panel de administración</h1>
            <small class="text-white-50">Sección Carnes</small>
          </div>
        </div>

        <div class="form-check form-switch m-0 text-white sound-switch">
          <input class="form-check-input" type="checkbox" id="soundSwitch" v-model="soundOn">
          <label class="form-check-label d-flex align-items-center gap-2" for="soundSwitch">
            <i :class="soundOn ? 'bi bi-volume-up' : 'bi bi-volume-mute'"></i>
            <span>Sonido</span>
          </label>
        </div>
      </div>

      <div class="card-body admin-body">
        <div class="admin-stats">
          <div class="stat-tile">
            <div class="stat-icon text-primary bg-primary-subtle">
              <i class="bi bi-people"></i>
            </div>
            <div class="stat-info">
              <div class="text-muted small">En espera</div>
              <div class="stat-num">{{ queueLength }}</div>
            </div>
          </div>

          <div class="stat-tile stat-tile-current">
            <div class="stat-info">
              <div class="text-muted">En atención</div>
              <div class="turn-now" :class="{ 'animate-pop': current }">{{ current || '—' }}</div>
            </div>
          </div>

          <div class="stat-tile">
            <div class="stat-icon text-dark bg-dark-subtle">
              <i class="bi bi-upc-scan"></i>
            </div>
            <div class="stat-info">
              <div class="text-muted small">Último emitido</div>
              <div class="stat-num">{{ lastIssuedFormatted }}</div>
            </div>
          </div>
        </div>

        <div class="admin-main">
          <section class="card card-modern queue-card">
            <div class="card-header d-flex align-items-center justify-content-between">
              <strong>En espera</strong>
              <span class="badge bg-primary-subtle text-primary">{{ queueLength }} turnos</span>
            </div>
            <div class="card-body p-0 queue-body">
              <ul v-if="queueLength" class="list-group list-group-flush queue-scroll">
                <li
                  v-for="q in queue"
                  :key="q"
                  class="list-group-item d-flex align-items-center justify-content-between"
                >
                  <div class="d-flex align-items-center gap-2">
                    <i class="bi bi-ticket-perforated text-muted"></i>
                    <span class="fw-semibold">{{ q }}</span>
                  </div>
                  <span class="badge bg-light text-muted">En cola</span>
                </li>
              </ul>
              <div v-else class="queue-empty text-muted">
                <i class="bi bi-inbox"></i>
                No hay turnos en espera
              </div>
            </div>
          </section>

          <section class="card card-modern actions-card">
            <div class="card-header d-flex align-items-center justify-content-between">
              <strong>Acciones</strong>
              <span class="kbd-hint">N · V · Esc · R</span>
            </div>
            <div class="card-body actions-body">
              <button class="btn btn-primary btn-call" :disabled="calling || !queueLength" @click="callNext">
                <i class="bi bi-megaphone-fill"></i>
                Llamar siguiente
              </button>
              <button class="btn btn-warning btn-recall" :disabled="!current || recalling" @click="recallCurrent">
                <i class="bi bi-arrow-repeat"></i>
                Volver a llamar
              </button>
              <button class="btn btn-outline-secondary btn-finish" :disabled="!current" @click="clearCurrent">
                <i class="bi bi-stop-circle"></i>
                Finalizar atención
              </button>

              <div class="actions-quiet">
                <router-link to="/ads-manager" class="btn btn-outline-info">
                  <i class="bi bi-images"></i>
                  Gestionar publicidad
                </router-link>
                <button class="btn btn-outline-dark" @click="logoutAdmin">
                  <i class="bi bi-door-closed"></i>
                  Cerrar sesión admin
                </button>
                <button class="btn btn-outline-danger" @click="resetAll">
                  <i class="bi bi-trash3"></i>
                  Reiniciar cola
                </button>
              </div>
            </div>
          </section>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import store from '../store'
import Swal from 'sweetalert2'
import { speakTurn } from '../speech'
import { computed, ref, onMounted, onBeforeUnmount } from 'vue'

const soundOn = ref(true)
const calling = ref(false)
const recalling = ref(false)

const queue = computed(() => Array.isArray(store.state.queue) ? store.state.queue : [])
const queueLength = computed(() => queue.value.length)
const current = computed(() => store.state.current ?? null)

const lastIssuedFormatted = computed(() => {
  const n = Number(store.state.lastIssued || 0)
  if (!n) return '—'
  const num = String(n).padStart(3, '0')
  const prefix = store.state.prefix
  return prefix ? `${prefix}-${num}` : num
})

function beep() {
  if (!soundOn.value) return
  try {
    const ctx = new (window.AudioContext || window.webkitAudioContext)()
    const o = ctx.createOscillator()
    const g = ctx.createGain()
    o.type = 'sine'
    o.frequency.value = 880
    o.connect(g)
    g.connect(ctx.destination)
    g.gain.setValueAtTime(0.0001, ctx.currentTime)
    g.gain.exponentialRampToValueAtTime(0.18, ctx.currentTime + 0.02)
    o.start()
    setTimeout(() => {
      g.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + 0.15)
      setTimeout(() => { o.stop(); ctx.close() }, 180)
    }, 120)
  } catch {}
}

async function callNext() {
  if (calling.value) return
  calling.value = true
  try {
    if (queueLength.value === 0) {
      Swal.fire('Sin turnos', 'La cola está vacía', 'info')
      return
    }
    const nextTurn = queue.value[0]
    store.callNext?.()
    if (soundOn.value) speakTurn(nextTurn)
    else beep()
    Swal.fire({ title: 'Llamando', text: `Turno ${nextTurn}`, icon: 'info', timer: 1100, showConfirmButton: false })
  } finally {
    setTimeout(() => (calling.value = false), 200)
  }
}

function recallCurrent() {
  if (recalling.value || !current.value) return
  recalling.value = true
  store.recallCurrent?.()
  if (soundOn.value && current.value) speakTurn(current.value)
  else beep()
  setTimeout(() => (recalling.value = false), 1500)
}

function clearCurrent() {
  if (!current.value) return
  Swal.fire({
    title: 'Finalizar atención',
    text: `¿Marcar como finalizado el turno ${current.value}?`,
    icon: 'question',
    showCancelButton: true,
    confirmButtonText: 'Sí, finalizar'
  }).then(res => {
    if (res.isConfirmed) {
      store.finalizeCurrent()
      Swal.fire('Finalizado', '', 'success')
    }
  })
}

function resetAll() {
  Swal.fire({
    title: '¿Reiniciar cola?',
    text: 'Se borrarán todos los turnos',
    icon: 'warning',
    showCancelButton: true,
    confirmButtonText: 'Sí, reiniciar'
  }).then(res => {
    if (res.isConfirmed) {
      store.resetQueue?.()
      Swal.fire('Reiniciado', '', 'success')
    }
  })
}

function logoutAdmin() {
  localStorage.removeItem('admin_pass_ok')
  Swal.fire({ title: 'Sesión cerrada', text: 'Se solicitará clave la próxima vez.', icon: 'success', timer: 1200, showConfirmButton: false })
}

function onKey(e) {
  if (Swal.isVisible()) return
  if (['INPUT', 'TEXTAREA', 'SELECT'].includes(e.target?.tagName)) return
  const key = e.key.toLowerCase()
  if (key === 'n') { e.preventDefault(); callNext() }
  else if (key === 'v') { e.preventDefault(); recallCurrent() }
  else if (e.key === 'Escape') { e.preventDefault(); clearCurrent() }
  else if (key === 'r') { e.preventDefault(); resetAll() }
}

onMounted(() => window.addEventListener('keydown', onKey))
onBeforeUnmount(() => window.removeEventListener('keydown', onKey))
</script>

<style scoped>
.admin-tablet {
  width: min(1240px, calc(100vw - 1.25rem));
  margin: 0.4rem auto 0;
  height: calc(100dvh - 4.9rem);
  min-height: 0;
}

.admin-card {
  height: 100%;
  display: flex;
  flex-direction: column;
  border: 1px solid rgba(196, 30, 58, .18);
  overflow: hidden;
}

.admin-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 0.75rem;
  background: linear-gradient(135deg, #C41E3A 0%, #1E40AF 100%);
  color: #fff;
  border-radius: .8rem .8rem 0 0;
  padding: 0.7rem 1rem;
}

.head-icon {
  width: 42px;
  height: 42px;
  border-radius: 12px;
  display: grid;
  place-items: center;
  background: rgba(255, 255, 255, .15);
  border: 1px solid rgba(255, 255, 255, .25);
  font-size: 1.2rem;
}

.sound-switch {
  min-height: 44px;
  display: flex;
  align-items: center;
  gap: 0.35rem;
  padding: 0 0.35rem;
}

.sound-switch .form-check-input {
  width: 2.6rem;
  height: 1.35rem;
  margin-top: 0;
}

.admin-body {
  flex: 1;
  min-height: 0;
  display: flex;
  flex-direction: column;
  gap: 0.7rem;
  padding: 0.75rem;
}

.admin-stats {
  display: grid;
  grid-template-columns: minmax(140px, 0.8fr) minmax(220px, 1.4fr) minmax(140px, 0.8fr);
  gap: 0.7rem;
}

.stat-tile {
  display: flex;
  align-items: center;
  gap: 0.8rem;
  border: 1px solid #eef1f4;
  border-radius: 14px;
  padding: 0.7rem 0.9rem;
  background: #fff;
  box-shadow: 0 4px 18px rgba(16, 24, 40, .04);
  min-height: 84px;
}

.stat-tile-current {
  justify-content: center;
  text-align: center;
  border: 2px solid #C41E3A;
  background: linear-gradient(180deg, #fff 0%, #fff5f6 100%);
}

.stat-icon {
  width: 46px;
  height: 46px;
  border-radius: 12px;
  display: grid;
  place-items: center;
  font-size: 1.2rem;
  flex: 0 0 auto;
}

.stat-num {
  font-size: clamp(1.6rem, 3vh, 2.1rem);
  font-weight: 800;
  line-height: 1;
}

.turn-now {
  font-size: clamp(3.1rem, 8vh, 4.8rem);
  font-weight: 800;
  line-height: 0.9;
  letter-spacing: 0.5px;
  color: #C41E3A;
}

.animate-pop { animation: pop .35s ease-in-out; }
@keyframes pop {
  0% { transform: scale(.92); opacity: .9; }
  60% { transform: scale(1.06); opacity: 1; }
  100% { transform: scale(1); }
}

.admin-main {
  flex: 1;
  min-height: 0;
  display: grid;
  grid-template-columns: minmax(0, 1.05fr) minmax(280px, 0.95fr);
  gap: 0.7rem;
}

.queue-card,
.actions-card {
  min-height: 0;
  display: flex;
  flex-direction: column;
  overflow: hidden;
}

.queue-body {
  flex: 1;
  min-height: 0;
  display: flex;
  flex-direction: column;
}

.queue-scroll {
  flex: 1;
  min-height: 0;
  overflow: auto;
  scrollbar-width: thin;
}

.queue-empty {
  flex: 1;
  display: grid;
  place-items: center;
  align-content: center;
  gap: 0.35rem;
  text-align: center;
  padding: 1rem;
}

.queue-empty i { font-size: 1.8rem; }

.actions-body {
  flex: 1;
  min-height: 0;
  display: flex;
  flex-direction: column;
  gap: 0.55rem;
  padding: 0.75rem;
}

.actions-body .btn {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 0.55rem;
  font-weight: 800;
  border-radius: 14px;
}

.btn-call {
  min-height: 78px;
  font-size: 1.45rem;
  background: #C41E3A;
  border-color: #C41E3A;
}

.btn-call:hover,
.btn-call:focus {
  background: #a81830;
  border-color: #a81830;
}

.btn-recall {
  min-height: 68px;
  font-size: 1.25rem;
  color: #1f2937;
  background: #f5c518;
  border-color: #e0b000;
}

.btn-recall:hover,
.btn-recall:focus {
  color: #1f2937;
  background: #e6b40a;
  border-color: #c99c00;
}

.btn-finish {
  min-height: 56px;
  font-size: 1.05rem;
  font-weight: 700;
}

.actions-quiet {
  margin-top: auto;
  padding-top: 0.7rem;
  border-top: 1px solid #e5e7eb;
  display: grid;
  gap: 0.45rem;
}

.actions-quiet .btn {
  min-height: 46px;
  font-size: 0.98rem;
  font-weight: 700;
}

.kbd-hint {
  font-family: ui-monospace, Menlo, Consolas, monospace;
  font-size: .8rem;
  color: #667085;
  background: #f3f4f6;
  border: 1px solid #e5e7eb;
  padding: .15rem .45rem;
  border-radius: .5rem;
}

@media (max-width: 991px), (orientation: portrait) {
  .admin-tablet {
    height: auto;
    min-height: calc(100dvh - 4.6rem);
  }

  .admin-card { height: auto; }

  .admin-stats,
  .admin-main {
    grid-template-columns: 1fr;
  }

  .queue-scroll { max-height: 220px; }
}

@media (orientation: landscape) and (max-height: 900px) {
  .admin-tablet {
    height: calc(100dvh - 76px - 0.4rem);
    margin-top: 0.4rem;
    margin-bottom: 0;
    overflow: hidden;
  }

  .admin-head { padding-top: 0.5rem; padding-bottom: 0.5rem; }
  .stat-tile { min-height: 76px; padding: 0.45rem 0.75rem; }
  .turn-now { font-size: clamp(2.8rem, 10vh, 4.2rem); }
}
</style>
