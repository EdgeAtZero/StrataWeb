import { ref, onMounted, onUnmounted } from 'vue'
import { useI18n } from './useI18n.js'

const MAX_RING_POINTS = 120

function readStoredApiKey() {
  try {
    const sess = sessionStorage.getItem('strata.monitor.key')
    if (sess) return sess
  } catch (_) {}
  try {
    const raw = localStorage.getItem('strata.apikey')
    if (!raw) return ''
    try {
      const parsed = JSON.parse(raw)
      return typeof parsed === 'string' ? parsed : ''
    } catch (_) {
      return raw
    }
  } catch (_) {
    return ''
  }
}

function readSavedInterval() {
  try {
    const n = Number(localStorage.getItem('strata.m3.pollIntervalMs'))
    return [1000, 2000, 5000].includes(n) ? n : 2000
  } catch (_) {
    return 2000
  }
}

function readSavedPaused() {
  try {
    return localStorage.getItem('strata.m3.paused') === '1'
  } catch (_) {
    return false
  }
}

export function useStrataMonitor() {
  const { t } = useI18n()

  const health = ref(null)
  const status = ref(null)
  const metrics = ref(null)
  const apiRequests = ref(null)

  const apiKey = ref(readStoredApiKey())
  const authRequired = ref(false)
  const errorMsg = ref('')
  const connected = ref(false)
  const lastUpdated = ref(null)

  const pollIntervalMs = ref(readSavedInterval())
  const paused = ref(readSavedPaused())

  // Model load / unload operation state
  const modelOp = ref(null) // null | 'load' | 'unload'

  // Frontend ring buffer for real-time VRAM & RAM (last 120 polling points)
  const resourceRing = ref([])
  let nextSeq = 0
  let seededHistory = false
  let apiRequestsUnsupported = false
  let timerId = null
  let inFlight = false

  function saveApiKey(key) {
    const clean = (key || '').trim()
    apiKey.value = clean
    try {
      sessionStorage.setItem('strata.monitor.key', clean)
      localStorage.setItem('strata.apikey', JSON.stringify(clean))
    } catch (_) {}
    authRequired.value = false
    pollOnce()
  }

  function makeHeaders(json = false) {
    const h = {}
    if (apiKey.value) {
      h.Authorization = `Bearer ${apiKey.value}`
    }
    if (json) {
      h['Content-Type'] = 'application/json'
    }
    return h
  }

  async function fetchJson(path, { optional = false } = {}) {
    const res = await fetch(path, {
      cache: 'no-store',
      headers: makeHeaders(false),
    })
    if (res.status === 401) {
      authRequired.value = true
      throw new Error(t('errors.authRequired'))
    }
    if (res.status === 404 && optional) {
      return { __notFound: true }
    }
    if (!res.ok) {
      let msg = `HTTP ${res.status}`
      try {
        const body = await res.json()
        if (body?.error?.message) msg = body.error.message
      } catch (_) {}
      throw new Error(msg)
    }
    return res.json()
  }

  async function controlModel(shouldLoad) {
    if (modelOp.value) return { ok: false, message: '' }
    modelOp.value = shouldLoad ? 'load' : 'unload'
    try {
      const res = await fetch(shouldLoad ? '/load' : '/unload', {
        method: 'POST',
        headers: makeHeaders(true),
        body: '{}',
      })
      let body = {}
      try {
        body = await res.json()
      } catch (_) {}

      if (res.status === 401) {
        authRequired.value = true
        return { ok: false, message: t('errors.authRequired') }
      }
      if (!res.ok) {
        const msg = body?.error?.message || `HTTP ${res.status}`
        return { ok: false, message: msg }
      }
      return { ok: true, status: body?.status || (shouldLoad ? 'loaded' : 'unloaded') }
    } catch (err) {
      return { ok: false, message: err?.message || t('errors.disconnected') }
    } finally {
      modelOp.value = null
      await pollOnce()
    }
  }

  function appendResourcePoint(nowSec, m, st) {
    const hw = m?.hardware || {}
    const gpu = st?.machine?.gpu || null
    const ram = st?.machine?.ram || null

    const vramUsedGib =
      typeof hw.gpu_mem_used === 'number'
        ? hw.gpu_mem_used / 1073741824
        : typeof gpu?.used_mib === 'number'
          ? gpu.used_mib / 1024
          : null

    const vramTotalGib =
      typeof hw.gpu_mem_total === 'number'
        ? hw.gpu_mem_total / 1073741824
        : typeof gpu?.total_mib === 'number'
          ? gpu.total_mib / 1024
          : null

    const ramUsedGib =
      typeof hw.ram_used === 'number'
        ? hw.ram_used / 1073741824
        : typeof ram?.used_gib === 'number'
          ? ram.used_gib
          : null

    const ramTotalGib =
      typeof hw.ram_total === 'number'
        ? hw.ram_total / 1073741824
        : typeof ram?.total_gib === 'number'
          ? ram.total_gib
          : null

    const gpuUtil =
      typeof hw.gpu_util === 'number'
        ? hw.gpu_util
        : typeof gpu?.util_pct === 'number'
          ? gpu.util_pct
          : null
    const cpuUtil = typeof hw.cpu === 'number' ? hw.cpu : null
    const gpuTemp =
      typeof hw.gpu_temp === 'number'
        ? hw.gpu_temp
        : typeof gpu?.temp_c === 'number'
          ? gpu.temp_c
          : null
    const gpuPower =
      typeof hw.gpu_power === 'number'
        ? hw.gpu_power
        : typeof gpu?.power_w === 'number'
          ? gpu.power_w
          : null

    if (!seededHistory && m?.history) {
      seededHistory = true
      const vHist = Array.isArray(m.history.gpu_mem_used) ? m.history.gpu_mem_used : []
      const rHist = Array.isArray(m.history.ram_used) ? m.history.ram_used : []
      const gUtilHist = Array.isArray(m.history.gpu_util) ? m.history.gpu_util : []
      const cUtilHist = Array.isArray(m.history.cpu) ? m.history.cpu : []
      const tempHist = Array.isArray(m.history.gpu_temp) ? m.history.gpu_temp : []
      const pwrHist = Array.isArray(m.history.gpu_power) ? m.history.gpu_power : []
      const count = Math.max(vHist.length, rHist.length, gUtilHist.length, cUtilHist.length, tempHist.length, pwrHist.length)
      if (count > 1) {
        const points = []
        for (let i = 0; i < count; i++) {
          const ts = nowSec - (count - i)
          const v = typeof vHist[i] === 'number' ? vHist[i] / 1073741824 : vramUsedGib
          const r = typeof rHist[i] === 'number' ? rHist[i] / 1073741824 : ramUsedGib
          const gu = typeof gUtilHist[i] === 'number' ? gUtilHist[i] : gpuUtil
          const cu = typeof cUtilHist[i] === 'number' ? cUtilHist[i] : cpuUtil
          const gt = typeof tempHist[i] === 'number' ? tempHist[i] : gpuTemp
          const gp = typeof pwrHist[i] === 'number' ? pwrHist[i] : gpuPower
          points.push({
            seq: nextSeq++,
            t: ts,
            vramGib: v != null ? Number(v.toFixed(2)) : null,
            vramPct: v != null && vramTotalGib ? Number(((v / vramTotalGib) * 100).toFixed(1)) : null,
            ramGib: r != null ? Number(r.toFixed(2)) : null,
            ramPct: r != null && ramTotalGib ? Number(((r / ramTotalGib) * 100).toFixed(1)) : null,
            gpuUtil: gu != null ? Number(gu.toFixed(1)) : null,
            cpuUtil: cu != null ? Number(cu.toFixed(1)) : null,
            gpuTemp: gt != null ? Number(gt.toFixed(1)) : null,
            gpuPower: gp != null ? Number(gp.toFixed(1)) : null,
          })
        }
        resourceRing.value = points.slice(-MAX_RING_POINTS)
        return
      }
    }

    if (
      vramUsedGib === null &&
      ramUsedGib === null &&
      gpuUtil === null &&
      cpuUtil === null &&
      gpuTemp === null &&
      gpuPower === null
    ) {
      return
    }

    const next = [
      ...resourceRing.value,
      {
        seq: nextSeq++,
        t: nowSec,
        vramGib: vramUsedGib != null ? Number(vramUsedGib.toFixed(2)) : null,
        vramPct:
          vramUsedGib != null && vramTotalGib
            ? Number(((vramUsedGib / vramTotalGib) * 100).toFixed(1))
            : null,
        ramGib: ramUsedGib != null ? Number(ramUsedGib.toFixed(2)) : null,
        ramPct:
          ramUsedGib != null && ramTotalGib
            ? Number(((ramUsedGib / ramTotalGib) * 100).toFixed(1))
            : null,
        gpuUtil: gpuUtil != null ? Number(gpuUtil.toFixed(1)) : null,
        cpuUtil: cpuUtil != null ? Number(cpuUtil.toFixed(1)) : null,
        gpuTemp: gpuTemp != null ? Number(gpuTemp.toFixed(1)) : null,
        gpuPower: gpuPower != null ? Number(gpuPower.toFixed(1)) : null,
      },
    ]
    resourceRing.value = next.length > MAX_RING_POINTS ? next.slice(-MAX_RING_POINTS) : next
  }

  async function pollOnce() {
    if (inFlight) return
    inFlight = true
    try {
      const [h, st, m] = await Promise.all([
        fetchJson('/health').catch(() => null),
        fetchJson('/v1/status'),
        fetchJson('/metrics?requests=all', { optional: true }),
      ])

      if (h) health.value = h
      if (st) status.value = st
      if (m && !m.__notFound) {
        metrics.value = m
      } else if (!apiRequestsUnsupported) {
        const reqs = await fetchJson('/api/requests', { optional: true })
        if (reqs?.__notFound) {
          apiRequestsUnsupported = true
        } else if (reqs && Array.isArray(reqs.requests)) {
          apiRequests.value = reqs.requests
        }
      }

      appendResourcePoint(Date.now() / 1000, m && !m.__notFound ? m : null, st)

      connected.value = true
      authRequired.value = false
      errorMsg.value = ''
      lastUpdated.value = new Date()
    } catch (err) {
      connected.value = false
      errorMsg.value = err?.message || t('errors.disconnected')
    } finally {
      inFlight = false
    }
  }

  function scheduleNext() {
    clearTimeout(timerId)
    if (paused.value) return
    if (typeof document !== 'undefined' && document.visibilityState === 'hidden') return
    timerId = setTimeout(async () => {
      if (!paused.value && (typeof document === 'undefined' || document.visibilityState !== 'hidden')) {
        await pollOnce()
      }
      scheduleNext()
    }, pollIntervalMs.value)
  }

  function onVisibilityChange() {
    if (typeof document === 'undefined') return
    if (document.visibilityState === 'hidden') {
      clearTimeout(timerId)
    } else if (!paused.value) {
      pollOnce().then(scheduleNext)
    }
  }

  function setPollInterval(ms) {
    if (![1000, 2000, 5000].includes(ms)) return
    pollIntervalMs.value = ms
    try {
      localStorage.setItem('strata.m3.pollIntervalMs', String(ms))
    } catch (_) {}
    if (!paused.value) scheduleNext()
  }

  function setPaused(val) {
    paused.value = Boolean(val)
    try {
      localStorage.setItem('strata.m3.paused', paused.value ? '1' : '0')
    } catch (_) {}
    if (!paused.value) {
      pollOnce().then(scheduleNext)
    } else {
      clearTimeout(timerId)
    }
  }

  function togglePause() {
    setPaused(!paused.value)
  }

  onMounted(async () => {
    if (typeof document !== 'undefined') {
      document.addEventListener('visibilitychange', onVisibilityChange)
    }
    await pollOnce()
    scheduleNext()
  })

  onUnmounted(() => {
    if (typeof document !== 'undefined') {
      document.removeEventListener('visibilitychange', onVisibilityChange)
    }
    clearTimeout(timerId)
  })

  return {
    health,
    status,
    metrics,
    apiRequests,
    resourceRing,
    apiKey,
    authRequired,
    errorMsg,
    connected,
    lastUpdated,
    pollIntervalMs,
    paused,
    modelOp,
    saveApiKey,
    setPollInterval,
    setPaused,
    togglePause,
    controlModel,
    pollOnce,
  }
}
