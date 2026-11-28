<template>
  <div class="ads-stage">
    <div v-if="showEmpty" class="ads-empty">
      <img src="/logo.png" alt="Diego Éxito" class="ads-empty-logo" />
      <p class="ads-empty-brand">Diego Éxito</p>
      <p class="ads-empty-tag">Siempre Contigo</p>
      <p class="ads-empty-hint">Sección Carnes</p>
    </div>

    <div
      v-for="layer in layerList"
      v-show="!showEmpty"
      :key="layer.id"
      class="ads-layer"
      :class="{
        'is-shown': layer.shown,
        'is-top': layer.onTop,
        'is-instant': layer.instant,
        'is-zoom': layer.zoom,
        'is-video': layer.ad?.type === 'video'
      }"
    >
      <img
        v-if="layer.ad?.type === 'image'"
        :key="layer.ad.path"
        :src="layer.ad.path"
        :alt="layer.ad.name || 'Publicidad'"
        class="ads-media"
        @error="onImageError(layer)"
      />
      <video
        v-else-if="layer.ad?.type === 'video'"
        :key="layer.ad.path"
        :ref="(el) => setVideoEl(layer.id, el)"
        class="ads-media"
        :src="layer.ad.path"
        muted
        playsinline
        :preload="layer.shown || layer.onTop ? 'auto' : 'metadata'"
        @ended="onVideoEnded(layer)"
        @error="onVideoError(layer)"
        @loadedmetadata="onVideoMeta(layer, $event)"
      />
    </div>
  </div>
</template>

<script setup>
import { computed, nextTick, onBeforeUnmount, reactive, ref, watch } from 'vue'

const IMAGE_MS = 5000
const FADE_MS = 700
const META_MS = 12000

const props = defineProps({
  ads: { type: Array, default: () => [] }
})

const playlist = ref([])
const failed = ref(new Set())
const currentIndex = ref(-1)
const activeId = ref('a')
const allFailed = ref(false)
const signature = ref('')

const layers = reactive({
  a: blankLayer('a'),
  b: blankLayer('b')
})

const layerList = computed(() => [layers.a, layers.b])
const showEmpty = computed(() => allFailed.value || playlist.value.length === 0)

const videoEls = new Map()
const metaTimers = new Map()
let imageTimer = null
let fadeTimer = null
let busy = false
let pendingList = null
let hopGuard = 0
let generation = 0
let endedDuringFade = false

const reduceMotion = typeof window !== 'undefined'
  && window.matchMedia('(prefers-reduced-motion: reduce)').matches
const fadeMs = reduceMotion ? 0 : FADE_MS

function blankLayer(id) {
  return { id, ad: null, shown: false, onTop: false, zoom: false, instant: false }
}

function listSignature(list) {
  return list.map((ad) => `${ad.type || ''}:${ad.path || ''}`).join('|')
}

function normalize(list) {
  return (Array.isArray(list) ? list : []).filter((ad) => ad?.path && ad.name !== 'logo.png')
}

function hiddenId() {
  return activeId.value === 'a' ? 'b' : 'a'
}

function activeLayer() {
  return layers[activeId.value]
}

function hiddenLayer() {
  return layers[hiddenId()]
}

function isFailed(ad) {
  return !ad?.path || failed.value.has(ad.path)
}

function nextValid(from) {
  const n = playlist.value.length
  if (!n) return -1
  for (let step = 1; step <= n; step++) {
    const i = (from + step) % n
    if (isFailed(playlist.value[i])) continue
    if (i === from) return -1
    return i
  }
  return -1
}

function validCount() {
  return playlist.value.filter((ad) => !isFailed(ad)).length
}

function setVideoEl(id, el) {
  if (el) videoEls.set(id, el)
  else videoEls.delete(id)
}

function clearImageTimer() {
  if (imageTimer) {
    clearTimeout(imageTimer)
    imageTimer = null
  }
}

function clearMetaTimer(id) {
  const timer = metaTimers.get(id)
  if (!timer) return
  clearTimeout(timer)
  metaTimers.delete(id)
}

function clearFadeTimer() {
  if (!fadeTimer) return
  clearTimeout(fadeTimer)
  fadeTimer = null
}

function armMetaTimeout(layer) {
  clearMetaTimer(layer.id)
  if (layer.ad?.type !== 'video') return
  const path = layer.ad.path
  const id = layer.id
  const timer = setTimeout(() => {
    const el = videoEls.get(id)
    if (!el || el.readyState < 1) failMedia(path, id)
  }, META_MS)
  metaTimers.set(id, timer)
}

function silenceVideo(el) {
  if (!el) return
  el.muted = true
  el.defaultMuted = true
  el.volume = 0
}

function parkVideo(el) {
  if (!el) return
  el.preload = 'metadata'
  silenceVideo(el)
  try { el.pause() } catch {}
  try { el.currentTime = 0 } catch {}
}

async function playVideo(el) {
  if (!el) return false
  el.preload = 'auto'
  silenceVideo(el)
  try { el.currentTime = 0 } catch {}
  try {
    await el.play()
    silenceVideo(el)
    return true
  } catch {
    return false
  }
}

function scheduleActive() {
  clearImageTimer()
  const ad = activeLayer().ad
  if (!ad || ad.type !== 'image') return
  if (validCount() <= 1) return
  imageTimer = setTimeout(() => { advance() }, IMAGE_MS)
}

function resetLayer(layer) {
  clearMetaTimer(layer.id)
  const el = videoEls.get(layer.id)
  try { el?.pause() } catch {}
  layer.instant = true
  layer.shown = false
  layer.onTop = false
  layer.zoom = false
  layer.ad = null
}

function teardownMedia() {
  generation++
  clearImageTimer()
  clearFadeTimer()
  busy = false
  endedDuringFade = false
  currentIndex.value = -1
  resetLayer(layers.a)
  resetLayer(layers.b)
}

function markFailed(path) {
  if (!path || failed.value.has(path)) return
  failed.value = new Set([...failed.value, path])
}

function failMedia(path, layerId) {
  if (!path) return
  const already = failed.value.has(path)
  markFailed(path)
  hopGuard++

  if (hopGuard > playlist.value.length + 1 || validCount() === 0) {
    allFailed.value = true
    teardownMedia()
    return
  }

  const layer = layers[layerId]
  const showingThis = layer && (layerId === activeId.value || layer.onTop) && (layer.shown || layer.onTop)
  if (!showingThis) {
    if (!already) {
      const alt = nextValid(currentIndex.value)
      if (alt >= 0) assignPreload(alt)
      else hiddenLayer().ad = null
    }
    return
  }

  if (busy) return
  const nxt = nextValid(currentIndex.value === -1 ? -1 : currentIndex.value)
  if (nxt < 0) {
    allFailed.value = true
    teardownMedia()
    return
  }
  crossfadeTo(nxt)
}

function onImageError(layer) {
  if (layer?.ad?.path) failMedia(layer.ad.path, layer.id)
}

function onVideoError(layer) {
  if (layer?.ad?.path) failMedia(layer.ad.path, layer.id)
}

function onVideoMeta(layer, event) {
  clearMetaTimer(layer.id)
  const el = event?.target
  if (!el) return
  silenceVideo(el)
  if (!Number.isFinite(el.duration) || el.duration <= 0) {
    failMedia(layer.ad?.path, layer.id)
    return
  }
  if (layer.id === activeId.value || layer.onTop) return
  parkVideo(el)
}

async function restartSameVideo(layer) {
  const el = videoEls.get(layer.id)
  if (!el) return
  try { el.pause() } catch {}
  const ok = await playVideo(el)
  if (!ok) failMedia(layer.ad?.path, layer.id)
  else hopGuard = 0
}

async function onVideoEnded(layer) {
  if (!layer?.ad || layer.ad.type !== 'video') return
  const el = videoEls.get(layer.id)
  if (el && (!Number.isFinite(el.duration) || el.duration <= 0)) {
    failMedia(layer.ad.path, layer.id)
    return
  }
  if (busy) {
    if (layer.onTop) endedDuringFade = true
    return
  }
  if (layer.id !== activeId.value || !layer.shown) return
  if (validCount() <= 1) {
    await restartSameVideo(layer)
    return
  }
  advance()
}

async function assignPreload(index) {
  const layer = hiddenLayer()
  if (index < 0) {
    resetLayer(layer)
    await nextTick()
    layer.instant = false
    return
  }
  const ad = playlist.value[index]
  if (!ad) return
  if (layer.ad?.path === ad.path && layer.ad?.type === ad.type) {
    const el = videoEls.get(layer.id)
    if (ad.type === 'video' && el && !layer.onTop && layer.id !== activeId.value) parkVideo(el)
    return
  }
  layer.instant = true
  layer.zoom = false
  layer.shown = false
  layer.onTop = false
  layer.ad = ad
  await nextTick()
  layer.instant = false
  if (ad.type === 'video') {
    const el = videoEls.get(layer.id)
    parkVideo(el)
    armMetaTimeout(layer)
  }
}

async function finishFade(incoming, outgoing, index, gen) {
  if (gen !== generation) return
  outgoing.instant = true
  outgoing.shown = false
  outgoing.onTop = false
  outgoing.zoom = false
  incoming.onTop = false
  activeId.value = incoming.id
  currentIndex.value = index
  hopGuard = 0
  await nextTick()
  if (gen !== generation) return
  outgoing.instant = false
  busy = false

  const follow = nextValid(index)
  if (follow >= 0) await assignPreload(follow)
  else resetLayer(outgoing)

  if (gen !== generation) return
  outgoing.instant = false

  if (pendingList) {
    const queued = pendingList
    pendingList = null
    reconcile(queued)
    return
  }

  if (endedDuringFade) {
    endedDuringFade = false
    const now = activeLayer()
    if (validCount() <= 1 && now.ad?.type === 'video') await restartSameVideo(now)
    else await advance()
    return
  }

  scheduleActive()
}

async function crossfadeTo(index) {
  if (busy || index < 0) return
  const ad = playlist.value[index]
  if (!ad || isFailed(ad)) {
    const alt = nextValid(currentIndex.value)
    if (alt < 0) {
      allFailed.value = validCount() === 0
      if (allFailed.value) teardownMedia()
      return
    }
    return crossfadeTo(alt)
  }
  if (activeLayer().ad?.path === ad.path) return

  const incoming = hiddenLayer()
  const outgoing = activeLayer()
  const gen = generation
  busy = true
  clearImageTimer()

  if (incoming.ad?.path !== ad.path) {
    incoming.instant = true
    incoming.zoom = false
    incoming.shown = false
    incoming.onTop = false
    incoming.ad = ad
    await nextTick()
    incoming.instant = false
  }
  if (gen !== generation) return

  incoming.onTop = true

  if (ad.type === 'video') {
    await nextTick()
    const el = videoEls.get(incoming.id)
    armMetaTimeout(incoming)
    const ok = await playVideo(el)
    if (gen !== generation) return
    if (!ok) {
      incoming.onTop = false
      incoming.shown = false
      busy = false
      markFailed(ad.path)
      hopGuard++
      if (hopGuard > playlist.value.length + 1 || validCount() === 0) {
        allFailed.value = true
        teardownMedia()
        return
      }
      const stay = activeLayer().ad
      const alt = nextValid(index)
      if (alt < 0 || stay?.path === playlist.value[alt]?.path) {
        if (stay && !isFailed(stay) && stay.type === 'video') await restartSameVideo(activeLayer())
        else if (stay && !isFailed(stay)) scheduleActive()
        else {
          allFailed.value = true
          teardownMedia()
        }
        return
      }
      return crossfadeTo(alt)
    }
  }

  if (outgoing.ad?.type === 'video') {
    try { videoEls.get(outgoing.id)?.pause() } catch {}
  }

  incoming.shown = true
  requestAnimationFrame(() => {
    if (gen === generation) incoming.zoom = true
  })

  clearFadeTimer()
  fadeTimer = setTimeout(() => {
    fadeTimer = null
    finishFade(incoming, outgoing, index, gen)
  }, fadeMs)
}

async function advance() {
  if (busy) return
  const nxt = nextValid(currentIndex.value)
  if (nxt < 0) return
  await crossfadeTo(nxt)
}

async function beginAt(index) {
  const ad = playlist.value[index]
  if (!ad) {
    allFailed.value = true
    teardownMedia()
    return
  }

  clearImageTimer()
  clearFadeTimer()
  busy = false
  endedDuringFade = false
  allFailed.value = false
  currentIndex.value = index
  activeId.value = 'a'

  resetLayer(layers.b)
  layers.a.ad = ad
  layers.a.shown = true
  layers.a.onTop = false
  layers.a.zoom = false
  layers.a.instant = true
  await nextTick()
  layers.a.instant = false
  requestAnimationFrame(() => {
    if (layers.a.ad?.path === ad.path) layers.a.zoom = true
  })

  if (ad.type === 'video') {
    await nextTick()
    let el = videoEls.get('a')
    if (!el) {
      await nextTick()
      el = videoEls.get('a')
    }
    armMetaTimeout(layers.a)
    const ok = await playVideo(el)
    if (!ok) {
      failMedia(ad.path, 'a')
      return
    }
  }

  hopGuard = 0
  const nxt = nextValid(index)
  if (nxt >= 0) await assignPreload(nxt)
  scheduleActive()
}

function reconcile(list) {
  const next = normalize(list)
  const sig = listSignature(next)
  if (sig === signature.value) return
  if (busy) {
    pendingList = next
    return
  }

  const previousPath = activeLayer().ad?.path || null
  signature.value = sig
  failed.value = new Set()
  hopGuard = 0
  allFailed.value = false
  playlist.value = next

  if (!next.length) {
    teardownMedia()
    return
  }

  if (previousPath) {
    const still = next.findIndex((ad) => ad.path === previousPath)
    if (still >= 0) {
      currentIndex.value = still
      const follow = nextValid(still)
      if (follow >= 0) assignPreload(follow)
      else {
        resetLayer(hiddenLayer())
        clearImageTimer()
      }
      if (next[still].type === 'image' && follow >= 0 && !imageTimer) scheduleActive()
      return
    }

    const startAt = nextValid(-1)
    if (startAt < 0) {
      teardownMedia()
      return
    }
    crossfadeTo(startAt)
    return
  }

  const first = nextValid(-1)
  if (first < 0) {
    teardownMedia()
    return
  }
  beginAt(first)
}

watch(() => props.ads, (list) => {
  reconcile(list)
}, { deep: true, immediate: true })

onBeforeUnmount(() => {
  generation++
  teardownMedia()
})
</script>

<style scoped>
.ads-stage {
  position: absolute;
  inset: 0;
  overflow: hidden;
  background: #0e0e0e;
}

.ads-layer {
  position: absolute;
  inset: 0;
  opacity: 0;
  z-index: 1;
  overflow: hidden;
  background: #0e0e0e;
  transition: opacity 700ms cubic-bezier(0.4, 0, 0.2, 1);
}

.ads-layer.is-shown { opacity: 1; }
.ads-layer.is-top { z-index: 3; }
.ads-layer.is-instant { transition: none; }
.ads-layer.is-video { background: #000; }

.ads-media {
  width: 100%;
  height: 100%;
  display: block;
}

img.ads-media {
  object-fit: cover;
  transform: scale(1);
  transform-origin: center center;
}

video.ads-media {
  object-fit: cover;
  object-position: center;
  background: #000;
}

.ads-layer.is-zoom img.ads-media {
  transform: scale(1.04);
  transition: transform 5.5s ease-out;
}

.ads-layer.is-instant img.ads-media {
  transition: none;
}

.ads-empty {
  position: absolute;
  inset: 0;
  z-index: 4;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  text-align: center;
  padding: 1.5rem;
  background:
    radial-gradient(circle at top, rgba(196, 30, 58, .16), transparent 55%),
    linear-gradient(160deg, #fff 0%, var(--diego-cream, #fef7ed) 100%);
  color: var(--diego-red-dark, #a61729);
}

.ads-empty-logo {
  width: min(180px, 42%);
  height: auto;
  object-fit: contain;
  margin-bottom: .75rem;
  filter: drop-shadow(0 8px 18px rgba(196, 30, 58, .25));
}

.ads-empty-brand {
  margin: 0;
  font-size: clamp(1.8rem, 4vh, 3rem);
  font-weight: 900;
  letter-spacing: .04em;
  color: var(--diego-red, #c41e3a);
}

.ads-empty-tag {
  margin: .35rem 0 0;
  font-size: clamp(1rem, 2vh, 1.35rem);
  font-weight: 700;
  color: var(--diego-blue, #1e40af);
}

.ads-empty-hint {
  margin: .85rem 0 0;
  font-size: .95rem;
  font-weight: 800;
  letter-spacing: .18em;
  text-transform: uppercase;
}

@media (prefers-reduced-motion: reduce) {
  .ads-layer,
  .ads-layer.is-zoom img.ads-media {
    transition: none;
  }
}
</style>
