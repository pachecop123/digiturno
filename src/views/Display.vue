<template>
  <div class="display-diegoexito" ref="rootEl">
    <!-- Botón flotante: Pantalla completa / Salir -->
    <button
      class="fs-btn btn btn-light btn-sm shadow"
      :class="{ 'is-idle': fsBtnIdle }"
      type="button"
      @click="toggleFullscreen"
      :title="isFullscreen ? 'Salir de pantalla completa' : 'Pantalla completa'"
    >
      <i :class="isFullscreen ? 'bi bi-fullscreen-exit' : 'bi bi-arrows-fullscreen'"></i>
    </button>

    <div class="display-container">
      <!-- Banner de Fecha y Hora -->
      <section class="datetime-banner">
        <div class="datetime-banner-content">
          <div class="date-section">
            <i class="bi bi-calendar3"></i>
            <span>{{ currentDate }}</span>
          </div>
          <div class="time-section">
            <i class="bi bi-clock"></i>
            <span>{{ currentTime }}</span>
          </div>
        </div>
      </section>

      <div class="display-grid-enhanced">
        <!-- Turno -->
        <section class="tile tile-turn-carniceria">
          <header class="tile-head-carniceria">
            <div class="icon-wrapper-carniceria">
              <i class="bi bi-person-lines-fill"></i>
            </div>
            <span class="section-title">Turno Actual - Sección Carnes</span>
          </header>

          <div class="tile-body-modern">
            <div class="turn-wrapper">
              <div class="turn-number-carniceria" :class="{ 'animate-number': popAnim }">
                {{ showing }}
              </div>
              <div class="turn-label-carniceria">Sección Carnes</div>
            </div>
          </div>

          <div v-if="recentTurns.length" class="recent-strip">
            <span class="recent-kicker">Últimos turnos</span>
            <ol class="recent-list">
              <li v-for="(turn, index) in recentTurns" :key="`${turn}-${index}`">{{ turn }}</li>
            </ol>
          </div>

          <footer class="tile-foot-carniceria">
            <span class="live-indicator-carniceria"></span>
            Siempre Contigo
          </footer>
        </section>

        <!-- Publicidad -->
        <section class="tile tile-ads-diegoexito">
          <header class="tile-head-carniceria">
            <div class="icon-wrapper-carniceria">
              <i class="bi bi-megaphone-fill"></i>
            </div>
            <span class="section-title">Diego Éxito - Ofertas</span>
          </header>

          <div class="tile-body-ads">
            <div v-if="isLoadingAds" class="ads-loading">
              <div class="spinner-border text-primary" role="status">
                <span class="visually-hidden">Cargando publicidad...</span>
              </div>
              <p class="mt-3">Cargando publicidad...</p>
            </div>
            <AdsStage v-else :ads="ads" />
          </div>

          <footer class="tile-foot-carniceria">
            Diego Éxito - Siempre Contigo
          </footer>
        </section>
      </div>
    </div>
  </div>
</template>

<script setup>
import { computed, ref, watch, onMounted, onBeforeUnmount } from 'vue'
import store, { socket } from '../store'
import AdsStage from '../components/AdsStage.vue'

/* Derivados del store */
const current      = computed(() => store.state?.current ?? null)
const lastAttended = computed(() => store.state?.lastAttended ?? null)
const prefix       = computed(() => store.state?.prefix || 'C')
const queue        = computed(() => Array.isArray(store.state?.queue) ? store.state.queue : [])

/* ===== Fecha y hora en tiempo real ===== */
const currentDate = ref('')
const currentTime = ref('')
let clockInterval = null

function updateClock() {
  const now = new Date()

  // Formato de fecha: "Lunes, 9 de Diciembre de 2025"
  currentDate.value = now.toLocaleDateString('es-CO', {
    weekday: 'long',
    year: 'numeric',
    month: 'long',
    day: 'numeric'
  })

  // Formato de hora: "14:30:45"
  currentTime.value = now.toLocaleTimeString('es-CO', {
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit'
  })
}

/* ===== Publicidades ===== */
const ads = ref([])
const isLoadingAds = ref(true)
const adsSignature = ref('')
let adsLoadSeq = 0

function adsSig(list) {
  return list.map((ad) => `${ad.type}:${ad.name}`).join('|')
}

async function loadAds() {
  const seq = ++adsLoadSeq
  try {
    const response = await fetch('/api/ads', { cache: 'no-cache' })
    const data = await response.json()
    if (seq !== adsLoadSeq) return
    const next = (Array.isArray(data) ? data : []).filter((ad) => ad.name !== 'logo.png')
    const sig = adsSig(next)
    if (!isLoadingAds.value && sig === adsSignature.value) return
    adsSignature.value = sig
    ads.value = next
  } catch (error) {
    console.error('Error cargando publicidades:', error)
    if (seq !== adsLoadSeq) return
    if (isLoadingAds.value) {
      adsSignature.value = ''
      ads.value = []
    }
  } finally {
    if (seq === adsLoadSeq) isLoadingAds.value = false
  }
}

function onAdsUpdated() {
  loadAds()
}

/* Prioridad de visualización */
const showing = computed(() =>
  current.value || lastAttended.value || queue.value[0] || `${prefix.value}-000`
)

/* Anunciar el turno por voz cuando cambia */
function announceTurn(turnNumber) {
  try {
    // Verificar si el navegador soporta Web Speech API
    if ('speechSynthesis' in window) {
      // Cancelar cualquier anuncio anterior
      window.speechSynthesis.cancel()
      
      // Crear el mensaje a pronunciar
      // Formatear el número del turno para que se pronuncie mejor
      const turnFormatted = String(turnNumber).replace(/-/g, ' ')
      const message = `Turno ${turnFormatted}. Por favor acérquese a la sección de carnes`
      
      // Crear el objeto de síntesis de voz
      const utterance = new SpeechSynthesisUtterance(message)
      
      // Configurar la voz (intentar usar español)
      const voices = window.speechSynthesis.getVoices()
      const spanishVoice = voices.find(voice => 
        voice.lang.startsWith('es') || voice.lang.includes('Spanish')
      )
      
      if (spanishVoice) {
        utterance.voice = spanishVoice
      } else {
        // Si no hay voz en español, usar la voz predeterminada
        utterance.lang = 'es-ES'
      }
      
      // Configurar propiedades de la voz
      utterance.rate = 0.9  // Velocidad (0.1 a 10)
      utterance.pitch = 1.0  // Tono (0 a 2)
      utterance.volume = 1.0  // Volumen (0 a 1)
      
      // Reproducir el anuncio
      window.speechSynthesis.speak(utterance)
      
      console.log('Anunciando turno:', turnNumber)
    } else {
      console.warn('El navegador no soporta síntesis de voz')
      // Fallback: reproducir sonido si no hay soporte de voz
      playFallbackSound()
    }
  } catch (error) {
    console.warn('Error al anunciar el turno:', error)
    // Fallback: reproducir sonido si hay error
    playFallbackSound()
  }
}

/* Sonido de respaldo si no hay soporte de voz */
function playFallbackSound() {
  try {
    const ctx = new (window.AudioContext || window.webkitAudioContext)()
    const o1 = ctx.createOscillator()
    const o2 = ctx.createOscillator()
    const g = ctx.createGain()
    
    // Crear un sonido de notificación (dos tonos ascendentes)
    o1.type = 'sine'
    o1.frequency.value = 523.25 // Do5
    o2.type = 'sine'
    o2.frequency.value = 659.25 // Mi5
    
    o1.connect(g)
    o2.connect(g)
    g.connect(ctx.destination)
    
    // Configurar volumen
    g.gain.setValueAtTime(0, ctx.currentTime)
    g.gain.linearRampToValueAtTime(0.3, ctx.currentTime + 0.05)
    
    // Primer tono
    o1.start(ctx.currentTime)
    o1.stop(ctx.currentTime + 0.15)
    
    // Segundo tono (más agudo)
    o2.start(ctx.currentTime + 0.15)
    o2.stop(ctx.currentTime + 0.3)
    
    // Fade out
    g.gain.linearRampToValueAtTime(0, ctx.currentTime + 0.3)
    
    // Limpiar contexto después de reproducir
    setTimeout(() => {
      ctx.close()
    }, 400)
  } catch (error) {
    console.warn('No se pudo reproducir el sonido de notificación:', error)
  }
}

/* Últimos turnos llamados (solo los anteriores al actual) */
const RECENT_KEY = 'digiturno_recent_turns'
const recentTurns = ref([])

function persistRecent() {
  try { sessionStorage.setItem(RECENT_KEY, JSON.stringify(recentTurns.value)) } catch {}
}

function restoreRecent() {
  try {
    const raw = sessionStorage.getItem(RECENT_KEY)
    const parsed = raw ? JSON.parse(raw) : []
    recentTurns.value = Array.isArray(parsed) ? parsed.filter(Boolean).slice(0, 3) : []
  } catch {
    recentTurns.value = []
  }
}
restoreRecent()

watch(current, (n, o) => {
  if (o && n !== o) {
    recentTurns.value = [o, ...recentTurns.value.filter((turn) => turn !== o)].slice(0, 3)
    persistRecent()
  }
})

watch(
  () => [store.state.lastIssued, store.state.current, store.state.lastAttended, queue.value.length, store.state.ts],
  ([issued, cur, last, qLen]) => {
    if (issued === 0 && !cur && !last && qLen === 0 && recentTurns.value.length) {
      recentTurns.value = []
      persistRecent()
    }
  }
)

/* Animación de número */
const popAnim = ref(false)
watch(showing, (n, o) => {
  if (n !== o) {
    popAnim.value = true
    setTimeout(() => (popAnim.value = false), 600)
    // Anunciar el turno por voz cuando cambia
    announceTurn(n)
  }
})

/* ===== Pantalla completa ===== */
const rootEl = ref(null)
const isFullscreen = ref(false)
const fsBtnIdle = ref(false)
let fsBtnTimer = null

function revealFsBtn() {
  fsBtnIdle.value = false
  if (fsBtnTimer) clearTimeout(fsBtnTimer)
  fsBtnTimer = setTimeout(() => {
    fsBtnIdle.value = true
  }, 3500)
}

function getFullscreenElement() {
  return document.fullscreenElement || document.webkitFullscreenElement || document.mozFullScreenElement || document.msFullscreenElement
}

function requestFs(el) {
  return el.requestFullscreen?.() || el.webkitRequestFullscreen?.() || el.mozRequestFullScreen?.() || el.msRequestFullscreen?.()
}

function exitFs() {
  return document.exitFullscreen?.() || document.webkitExitFullscreen?.() || document.mozCancelFullScreen?.() || document.msExitFullscreen?.()
}

async function toggleFullscreen() {
  if (getFullscreenElement()) {
    try { await exitFs() } catch {}
  } else {
    const el = rootEl.value || document.documentElement
    try {
      const r = requestFs(el)
      if (r && typeof r.then === 'function') await r
    } catch {}
  }
}

function onFsChange() {
  const fs = !!getFullscreenElement()
  isFullscreen.value = fs
  document.body.classList.toggle('hide-navbar', fs)
  document.body.classList.toggle('fullscreen-mode', fs)
}


/* Auto-actualización de anuncios */
let adsRefreshInterval = null

onMounted(() => {
  revealFsBtn()
  window.addEventListener('mousemove', revealFsBtn)

  document.addEventListener('fullscreenchange', onFsChange)
  document.addEventListener('webkitfullscreenchange', onFsChange)
  document.addEventListener('mozfullscreenchange', onFsChange)
  document.addEventListener('MSFullscreenChange', onFsChange)

  // Cargar voces para síntesis de voz (necesario en algunos navegadores)
  if ('speechSynthesis' in window) {
    // Algunos navegadores necesitan que se carguen las voces primero
    const loadVoices = () => {
      const voices = window.speechSynthesis.getVoices()
      if (voices.length > 0) {
        console.log('Voces disponibles:', voices.length)
        const spanishVoices = voices.filter(v => v.lang.startsWith('es'))
        if (spanishVoices.length > 0) {
          console.log('Voces en español encontradas:', spanishVoices.length)
        }
      }
    }
    
    // Cargar voces inmediatamente
    loadVoices()
    
    // Algunos navegadores cargan las voces de forma asíncrona
    if (window.speechSynthesis.onvoiceschanged !== undefined) {
      window.speechSynthesis.onvoiceschanged = loadVoices
    }
  }

  // Iniciar reloj
  updateClock()
  clockInterval = setInterval(updateClock, 1000)

  socket.on('ads-updated', onAdsUpdated)
  loadAds()

  // Respaldo: solo aplica la lista si los archivos cambiaron
  adsRefreshInterval = setInterval(loadAds, 5 * 60 * 1000)
})

onBeforeUnmount(() => {
  window.removeEventListener('mousemove', revealFsBtn)
  if (fsBtnTimer) clearTimeout(fsBtnTimer)

  document.removeEventListener('fullscreenchange', onFsChange)
  document.removeEventListener('webkitfullscreenchange', onFsChange)
  document.removeEventListener('mozfullscreenchange', onFsChange)
  document.removeEventListener('MSFullscreenChange', onFsChange)

  socket.off('ads-updated', onAdsUpdated)

  // Detener reloj
  if (clockInterval) {
    clearInterval(clockInterval)
  }

  if (adsRefreshInterval) {
    clearInterval(adsRefreshInterval)
  }
})
</script>

<style scoped>
/* ===== Botón flotante de pantalla completa ===== */
.fs-btn {
  position: fixed;
  top: 14px;
  right: 14px;
  z-index: 1060;
  border-radius: 10px;
  padding: .4rem .6rem;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  opacity: .72;
  transition: opacity .45s ease;
}
.fs-btn:hover,
.fs-btn:focus-visible { opacity: 1; }
.fs-btn.is-idle {
  opacity: 0;
  pointer-events: none;
}
.fs-btn i { font-size: 1.1rem; }

/* =========================
   Paleta y sizing (scoped)
   ========================= */
.display-diegoexito {
  --diego-red: #C41E3A;
  --diego-red-dark: #A61729;
  --diego-red-light: #DC143C;
  --diego-blue: #1E40AF;
  --diego-blue-dark: #1D4ED8;
  --diego-white: #FFFFFF;
  --diego-cream: #FEF7ED;
}

.display-diegoexito {
  background: radial-gradient(ellipse at top, var(--diego-red) 0%, var(--diego-red-dark) 35%, #8B0000 100%);
  background-attachment: fixed;
  height: 100dvh;
  max-height: 100dvh;
  min-height: 100dvh;
  color: var(--diego-white);
  position: relative;
  display: flex;
  flex-direction: column;
  overflow: hidden;
  padding: clamp(.55rem, 1.4vh, 1.1rem) 0;
  box-sizing: border-box;
}

.display-diegoexito::before {
  content: '';
  position: absolute; inset: 0;
  background: linear-gradient(135deg, rgba(196, 30, 58, 0.08) 0%, rgba(30, 64, 175, 0.08) 100%);
  -webkit-backdrop-filter: blur(0.5px);
  backdrop-filter: blur(0.5px);
}

.display-container {
  position: relative;
  z-index: 1;
  width: min(1720px, 96vw);
  margin: 0 auto;
  flex: 1 1 auto;
  min-height: 0;
  display: flex;
  flex-direction: column;
}

.display-grid-enhanced {
  flex: 1 1 auto;
  min-height: 0;
  width: 100%;
  display: grid;
  gap: 1.75rem;
  grid-template-columns: minmax(420px, 33%) minmax(0, 1fr);
  grid-template-rows: minmax(0, 1fr);
  align-items: stretch;
}

/* Tarjetas */
.tile {
  background: rgba(255, 255, 255, 0.96);
  border: 2px solid rgba(196, 30, 58, 0.28);
  border-radius: 20px;
  box-shadow: 0 12px 40px rgba(196, 30, 58, 0.28);
  display: flex;
  flex-direction: column;
  min-height: 0;
  height: 100%;
  overflow: hidden;
  position: relative;
}
.tile::before {
  content: '';
  position: absolute; left: 0; right: 0; top: 0; height: 3px;
  background: linear-gradient(90deg, var(--diego-red) 0%, var(--diego-blue) 50%, var(--diego-red) 100%);
}

/* Header */
.tile-head-carniceria {
  background: linear-gradient(135deg, var(--diego-red) 0%, var(--diego-red-dark) 100%);
  padding: clamp(.7rem, 1.4vh, 1.15rem) 1.25rem;
  display: flex; align-items: center; gap: 1rem;
  flex: 0 0 auto;
}
.icon-wrapper-carniceria {
  background: var(--diego-white); color: var(--diego-red);
  width: 48px; height: 48px; border-radius: 12px;
  box-shadow: 0 4px 15px rgba(0, 0, 0, .18);
  display: grid; place-items: center; flex: 0 0 auto;
}
.icon-wrapper-carniceria i { font-size: 1.55rem; }
.section-title {
  font-weight: 800;
  font-size: clamp(1.4rem, 2.3vh, 1.85rem);
  color: var(--diego-white);
  text-shadow: 0 2px 4px rgba(0, 0, 0, .28);
  letter-spacing: .4px;
  line-height: 1.15;
}

/* Turno */
.tile-body-modern {
  flex: 1 1 auto;
  min-height: 0;
  display: grid;
  place-items: center;
  padding: clamp(.6rem, 1.5vh, 1.5rem);
  background: var(--diego-white);
}
.turn-wrapper { text-align: center; position: relative; max-width: 100%; }
.turn-number-carniceria {
  font-family: 'Arial Black', Arial, sans-serif;
  font-weight: 900;
  font-size: clamp(10rem, 23vh, 15.5rem);
  line-height: 0.95;
  letter-spacing: .04em;
  color: var(--diego-red);
  text-shadow: 0 4px 20px rgba(196, 30, 58, 0.26);
  position: relative;
  margin-bottom: .35rem;
}
.turn-number-carniceria::after {
  content: ''; position: absolute; bottom: -20px; left: 50%; transform: translateX(-50%);
  width: 9.5rem; height: 8px; border-radius: 4px;
  background: linear-gradient(135deg, var(--diego-blue) 0%, var(--diego-blue-dark) 100%);
  box-shadow: 0 2px 15px rgba(30, 64, 175, .42);
}
.turn-label-carniceria {
  margin-top: clamp(1.7rem, 3.2vh, 2.35rem);
  font-size: clamp(1.45rem, 2.4vh, 1.95rem);
  font-weight: 800;
  letter-spacing: .22em;
  text-transform: uppercase;
  color: var(--diego-blue);
  text-shadow: 0 2px 4px rgba(30, 64, 175, .18);
}

.recent-strip {
  flex: 0 0 auto;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 1rem;
  padding: .7rem 1rem .8rem;
  background: var(--diego-cream);
  border-top: 1px solid rgba(196, 30, 58, .12);
}
.recent-kicker {
  font-size: clamp(1rem, 1.6vh, 1.25rem);
  font-weight: 800;
  letter-spacing: .06em;
  text-transform: uppercase;
  color: var(--diego-red-dark);
  white-space: nowrap;
}
.recent-list {
  display: flex;
  gap: .55rem;
  list-style: none;
  margin: 0;
  padding: 0;
}
.recent-list li {
  min-width: 4.6rem;
  padding: .28rem .75rem;
  border-radius: 999px;
  background: #fff;
  color: var(--diego-blue);
  font-weight: 800;
  font-size: clamp(1.2rem, 2vh, 1.55rem);
  text-align: center;
  border: 1px solid rgba(30, 64, 175, .18);
}

/* Banner de Fecha y Hora */
.datetime-banner {
  /* ========================================
     AJUSTES PERSONALIZABLES DEL BANNER
     Cambia estos valores a tu gusto:
     ======================================== */
  --banner-margin-bottom: clamp(.55rem, 1.2vh, 1rem);
  --banner-border-radius: 20px;
  --banner-padding-vertical: clamp(.6rem, 1.2vh, 1rem);
  --banner-padding-horizontal: clamp(1.25rem, 2vw, 2.25rem);
  --banner-gap: 1.5rem;

  --fecha-texto-size: clamp(1.5rem, 2.5vh, 2.1rem);
  --hora-texto-size: clamp(2rem, 3.4vh, 2.8rem);
  --icono-size: clamp(1.85rem, 3vh, 2.45rem);
  --icon-text-gap: 0.75rem;
  /* ======================================== */

  flex: 0 0 auto;
  width: 100%;
  background: linear-gradient(135deg, rgba(255, 255, 255, 0.98) 0%, rgba(255, 255, 255, 0.95) 100%);
  border: 2px solid rgba(196, 30, 58, 0.28);
  border-radius: var(--banner-border-radius);
  box-shadow: 0 8px 32px rgba(196, 30, 58, 0.25);
  margin-bottom: var(--banner-margin-bottom);
  overflow: hidden;
}

.datetime-banner-content {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: var(--banner-padding-vertical) var(--banner-padding-horizontal);
  gap: var(--banner-gap);
  flex-wrap: wrap;
}

.date-section,
.time-section {
  display: flex;
  align-items: center;
  gap: var(--icon-text-gap);
}

.date-section {
  flex: 1;
  min-width: 300px;
}

.date-section i {
  font-size: var(--icono-size);
  color: var(--diego-red);
}

.date-section span {
  font-size: var(--fecha-texto-size);
  font-weight: 800;
  color: var(--diego-red);
  text-transform: capitalize;
  letter-spacing: 0.5px;
}

.time-section {
  flex-shrink: 0;
}

.time-section i {
  font-size: var(--icono-size);
  color: var(--diego-blue);
}

.time-section span {
  font-family: 'Courier New', monospace;
  font-size: var(--hora-texto-size);
  font-weight: 800;
  color: var(--diego-blue);
  letter-spacing: 0.1em;
  text-shadow: 0 2px 8px rgba(30, 64, 175, 0.2);
}

@media (max-width: 768px) {
  .datetime-banner-content {
    flex-direction: column;
    padding: 1rem 1.5rem;
    gap: 1rem;
  }

  .date-section {
    min-width: unset;
    width: 100%;
    justify-content: center;
  }

  .time-section {
    width: 100%;
    justify-content: center;
  }

  .date-section span {
    font-size: 1.1rem;
  }

  .time-section span {
    font-size: 2rem;
  }
}

/* Footer */
.tile-foot-carniceria {
  flex: 0 0 auto;
  background: linear-gradient(135deg, var(--diego-blue) 0%, var(--diego-blue-dark) 100%);
  padding: clamp(.55rem, 1.1vh, .85rem) 1.25rem;
  text-align: center;
  color: var(--diego-white);
  font-size: clamp(1.15rem, 1.8vh, 1.4rem);
  font-weight: 700;
  display: flex;
  gap: .5rem;
  align-items: center;
  justify-content: center;
}
.live-indicator-carniceria {
  width: 10px; height: 10px; border-radius: 50%; background: #10b981;
  animation: pulse 2s infinite; box-shadow: 0 0 15px rgba(16, 185, 129, .75);
}
@keyframes pulse { 0%,100%{opacity:1; transform:scale(1)} 50%{opacity:.65; transform:scale(1.2)} }

/* Publicidad - Contenedor principal */
.tile-body-ads {
  flex: 1 1 auto;
  min-height: 0;
  position: relative;
  overflow: hidden;
  background: #141414;
  display: flex;
  flex-direction: column;
}

.tile-body-ads .ads-loading {
  width: 100%;
  height: 100%;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  text-align: center;
  color: #6c757d;
}

/* Animación del turno */
.animate-number { animation: popCarniceria .6s cubic-bezier(.68,-.55,.265,1.55); }
@keyframes popCarniceria {
  0% { transform: scale(.78); opacity: .75; filter: brightness(1.45); }
  45% { transform: scale(1.08); filter: brightness(1.15); }
  100% { transform: scale(1); opacity: 1; filter: none; }
}

/* En pantallas angostas se apila y se permite scroll */
@media (max-width: 991px) {
  .display-diegoexito {
    height: auto;
    max-height: none;
    min-height: 100dvh;
    overflow: visible;
  }
  .display-container { min-height: auto; }
  .display-grid-enhanced {
    flex: none;
    grid-template-columns: 1fr;
    grid-template-rows: auto;
  }
  .tile { height: auto; min-height: 68dvh; }
  .turn-number-carniceria { font-size: clamp(4.5rem, 22vw, 8rem); }
}

/* Accesibilidad / motion */
@media (prefers-reduced-motion: reduce) {
  .tile, .tile:hover, .animate-number, .carousel { animation: none !important; transition: none !important; }
}
</style>
