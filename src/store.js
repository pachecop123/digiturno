// src/store.js
import { reactive } from 'vue'
import { io } from 'socket.io-client'

const STORAGE_KEY  = 'digiturno_state_v1'
const CHANNEL_NAME = 'digiturno_channel_v1'

const state = reactive({
  queue: [],         // turnos en espera
  current: null,     // en atención
  lastIssued: 0,     // contador
  // prefix: 'C',       // prefijo
  prefix: '',       // prefijo
  lastAttended: null,// último atendido ✅
  lastServed: null,  // turno que estaba en atención al llamar el siguiente
  recallTick: 0,     // aumenta en cada "volver a llamar"
  lastRecallAt: 0,
  ts: 0,             // marca de tiempo para ordenar estados
})

// Mismo origen que la página: Vite (3000) hace de proxy en desarrollo
// y node server.js atiende Socket.IO directo en producción.
const socket = io(window.location.origin, {
  transports: ['websocket', 'polling'],
  forceNew: true,
  timeout: 20000,
  rejectUnauthorized: false,
  // Configuraciones adicionales para estabilidad
  reconnection: true,
  reconnectionAttempts: 5,
  reconnectionDelay: 1000
})

// Canal entre pestañas (fallback para misma máquina)
let channel = null
try {
  if ('BroadcastChannel' in window) {
    channel = new BroadcastChannel(CHANNEL_NAME)
  }
} catch {}

/* Helpers */
function format(n) {
  if (state.prefix === '') {
    return String(n).padStart(3, '0')
  }
  return `${state.prefix}-${String(n).padStart(3, '0')}`
}

function toPlain() {
  return {
    queue: Array.isArray(state.queue) ? [...state.queue] : [],
    current: state.current ?? null,
    lastIssued: Number(state.lastIssued) || 0,
    prefix: state.prefix || '',
    lastAttended: state.lastAttended ?? null,     // ✅ incluir en payload
    lastServed: state.lastServed ?? null,
    ts: Date.now(),
  }
}

function apply(data) {
  if (!data || typeof data !== 'object') return
  if (state.ts && data.ts && data.ts <= state.ts) return

  const nextQueue = Array.isArray(data.queue) ? data.queue : []
  state.queue.splice(0, state.queue.length, ...nextQueue)
  state.current      = data.current ?? null
  state.lastIssued   = Number(data.lastIssued || 0)
  state.prefix       = data.prefix || ''
  state.lastAttended = data.lastAttended ?? null  // ✅ aplicar remoto
  state.lastServed   = data.lastServed ?? null
  state.ts           = data.ts || Date.now()
}

function saveAndSync() {
  const payload = toPlain()
  try { localStorage.setItem(STORAGE_KEY, JSON.stringify(payload)) } catch {}
  try { channel?.postMessage({ type: 'SYNC', payload }) } catch {}
}

/* Acciones */
function issueTicket() {
  console.log('Cliente: Emitiendo issueTicket')
  socket.emit('issueTicket')
  // El estado se actualizará vía socket
  return format(state.lastIssued + 1) // Estimado, se confirmará con el estado del servidor
}

function callNext() {
  console.log('Cliente: Emitiendo callNext')
  socket.emit('callNext')
  // El estado se actualizará vía socket
}

function finalizeCurrent() {
  console.log('Cliente: Emitiendo finalizeCurrent')
  socket.emit('finalizeCurrent')
  // El estado se actualizará vía socket
}

function resetQueue() {
  console.log('Cliente: Emitiendo resetQueue')
  socket.emit('resetQueue')
  // El estado se actualizará vía socket
}

function recallCurrent() {
  console.log('Cliente: Emitiendo recallCurrent')
  socket.emit('recallCurrent')
}

// Escuchar actualizaciones del servidor
socket.on('state', (data) => {
  console.log('Cliente: Recibido estado del servidor:', data)
  apply(data)
  // Guardar en localStorage como respaldo
  try { localStorage.setItem(STORAGE_KEY, JSON.stringify(data)) } catch {}
})

socket.on('turnRecalled', (payload) => {
  state.lastRecallAt = Number(payload?.timestamp) || Date.now()
  state.recallTick = (Number(state.recallTick) || 0) + 1
})

// Eventos de conexión
socket.on('connect', () => {
  console.log('Cliente: Conectado al servidor Socket.IO')
})

socket.on('disconnect', () => {
  console.log('Cliente: Desconectado del servidor Socket.IO')
})

socket.on('connect_error', (error) => {
  console.error('Cliente: Error de conexión Socket.IO:', error)
})

// Carga inicial desde localStorage (por si el servidor no está disponible)
function load() {
  try {
    const raw = localStorage.getItem(STORAGE_KEY)
    if (!raw) return
    apply(JSON.parse(raw))
  } catch {}
}
load()

/* Eventos de sincronía (fallback para misma máquina) */
window.addEventListener('storage', (e) => {
  if (e.key !== STORAGE_KEY || !e.newValue) return
  try { apply(JSON.parse(e.newValue)) } catch {}
})

if (channel) {
  channel.onmessage = (ev) => {
    if (ev?.data?.type === 'SYNC') apply(ev.data.payload)
  }
}

export { socket }
export default { state, issueTicket, callNext, finalizeCurrent, resetQueue, recallCurrent }
