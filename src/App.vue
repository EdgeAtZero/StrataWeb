<template>
  <v-app>
    <v-main>
      <v-container class="monitor-container py-5 px-4 px-sm-6" fluid>
        <div class="d-flex flex-column ga-4">
          <!-- Top Status Bar (Minimal: Model Load/Unload + Settings) -->
          <TopStatusBar
            :model-name="modelName"
            :context-label="contextLabel"
            :engine-version="engineVersion"
            :gpu-name="gpuName"
            :uptime-label="uptimeLabel"
            :run-state="runState"
            :connected="connected"
            :is-loaded="isLoaded"
            :is-busy="isBusy"
            :model-op="modelOp"
            :paused="paused"
            :auth-required="authRequired"
            @load-model="handleModelControl(true)"
            @unload-model="handleModelControl(false)"
            @open-settings="settingsDialog = true"
          />

          <!-- Error Alert -->
          <v-alert
            v-if="errorMsg"
            type="error"
            variant="tonal"
            rounded="xl"
            density="comfortable"
          >
            <div class="d-flex align-center justify-space-between flex-wrap ga-2">
              <span>{{ errorMsg }}</span>
              <v-btn size="small" variant="text" @click="pollOnce">{{ t('app.retry') }}</v-btn>
            </div>
          </v-alert>

          <!-- Complete M3 Model Work State Card (Idle / Unloaded / Reading / Generating / Queued / Error / Loading) -->
          <ModelStateCard
            :live="metrics?.live || {}"
            :in-flight="status?.activity?.in_flight ?? 0"
            :connected="connected"
            :is-loaded="isLoaded"
            :model-op="modelOp"
            :error-msg="errorMsg"
          />

          <!-- Core KPI Cards -->
          <KpiCardsGrid
            :speed-card="speedCard"
            :totals-requests="totalsRequests"
            :vram-card="vramCard"
            :ram-card="ramCard"
            :cache-card="cacheCard"
            :conv-cache-card="convCacheCard"
            :draft-card="draftCard"
          />

          <!-- Bento Workspace: Charts + Recent Requests Table -->
          <ChartsSection
            :requests="normalizedRequests"
            :resource-ring="resourceRing"
            :palette="palette"
          >
            <template #requests-table>
              <RecentRequestsTable
                :requests="normalizedRequests"
                :last-updated="lastUpdated"
                :paused="paused"
              />
            </template>
          </ChartsSection>
        </div>
      </v-container>
    </v-main>

    <!-- Dedicated Settings Dialog -->
    <SettingsDialog
      v-model="settingsDialog"
      :lang-setting="langSetting"
      :theme-mode="themeMode"
      :seed-hex="seedHex"
      :poll-interval-ms="pollIntervalMs"
      :paused="paused"
      :current-key="apiKey"
      @update:lang-setting="setLang"
      @update:theme-mode="setMode"
      @update:seed-hex="setSeedHex"
      @update:poll-interval-ms="setPollInterval"
      @update:paused="setPaused"
      @save-key="saveApiKey"
    />

    <!-- Material Design 3 Inverse-Surface Snackbar -->
    <v-snackbar
      v-model="toast.show"
      :timeout="3500"
      location="bottom center"
      class="m3-snackbar"
    >
      <div class="d-flex align-center ga-2">
        <span class="status-dot" :style="{ background: toastDotColor }"></span>
        <span>{{ toast.text }}</span>
      </div>
    </v-snackbar>
  </v-app>
</template>

<script setup>
import { ref, reactive, computed, watch } from 'vue'
import { useI18n } from './composables/useI18n.js'
import { useM3Theme } from './composables/useM3Theme.js'
import { useStrataMonitor } from './composables/useStrataMonitor.js'
import { fmtNum, fmtInt, fmtTokens, fmtCtx, formatUnixTime } from './utils/format.js'
import TopStatusBar from './components/TopStatusBar.vue'
import ModelStateCard from './components/ModelStateCard.vue'
import KpiCardsGrid from './components/KpiCardsGrid.vue'
import ChartsSection from './components/ChartsSection.vue'
import RecentRequestsTable from './components/RecentRequestsTable.vue'
import SettingsDialog from './components/SettingsDialog.vue'

const { langSetting, resolvedLocale, setLang, t } = useI18n()
const { mode: themeMode, seedHex, palette, setMode, setSeedHex } = useM3Theme()

const {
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
  controlModel,
  pollOnce,
} = useStrataMonitor()

const settingsDialog = ref(false)
watch(authRequired, (req) => {
  if (req) settingsDialog.value = true
})

const toast = reactive({ show: false, text: '', color: 'primary' })
const toastDotColor = computed(() => {
  if (toast.color === 'success') return palette.value.success
  if (toast.color === 'error') return palette.value.error
  return palette.value.primary
})
function showToast(text, color = 'primary') {
  toast.text = text
  toast.color = color
  toast.show = true
}

async function handleModelControl(shouldLoad) {
  if (shouldLoad) {
    showToast(t('model.toastLoading'), 'primary')
  }
  const res = await controlModel(shouldLoad)
  if (res.ok) {
    showToast(shouldLoad ? t('model.toastLoaded') : t('model.toastUnloaded'), 'success')
  } else if (res.message) {
    showToast(t('model.toastFailed', { msg: res.message }), 'error')
  }
}

// ==================== DERIVED STATUS ====================
const modelName = computed(() => {
  return metrics.value?.engine?.model || status.value?.model || health.value?.model || t('app.title')
})

const contextLabel = computed(() => {
  void resolvedLocale.value
  const ctx =
    metrics.value?.engine?.max_context ||
    status.value?.context?.native ||
    status.value?.cache_max_tokens ||
    health.value?.max_context
  return ctx ? t('app.contextSuffix', { ctx: fmtCtx(ctx) }) : ''
})

const engineVersion = computed(() => metrics.value?.engine?.version || status.value?.engine || '')

const gpuName = computed(() => {
  return metrics.value?.hardware_static?.gpu_name || status.value?.machine?.gpu?.name || ''
})

const uptimeLabel = computed(() => {
  void resolvedLocale.value
  const s = status.value?.uptime_s
  if (typeof s !== 'number' || s < 0) return ''
  const h = Math.floor(s / 3600)
  const m = Math.floor((s % 3600) / 60)
  const timeStr = h > 0 ? `${h}h ${m}m` : m > 0 ? `${m}m` : `${s}s`
  return t('app.uptime', { time: timeStr })
})

const isLoaded = computed(() => {
  const liveState = metrics.value?.live?.state
  if (typeof status.value?.loaded === 'boolean') return status.value.loaded
  if (typeof health.value?.loaded === 'boolean') return health.value.loaded
  return liveState != null && liveState !== 'unloaded'
})

const isBusy = computed(() => {
  const live = metrics.value?.live
  const slotBusy = Array.isArray(live?.slots) && live.slots.some((s) => s.state !== 'idle')
  const liveBusy =
    live?.state === 'reading' ||
    live?.state === 'generating' ||
    (live?.queued ?? 0) > 0 ||
    (live?.waiting ?? 0) > 0 ||
    slotBusy
  const inFlight = (status.value?.activity?.in_flight ?? 0) > 0
  return liveBusy || inFlight
})

const runState = computed(() => {
  void resolvedLocale.value
  if (!connected.value && !status.value && !metrics.value) {
    return { key: 'offline', label: t('state.connecting'), active: false }
  }
  if (!connected.value) {
    return { key: 'offline', label: t('state.offline'), active: false }
  }
  const liveState = metrics.value?.live?.state
  const inFlight = status.value?.activity?.in_flight ?? 0

  if (liveState === 'generating') return { key: 'generating', label: t('state.generating'), active: true }
  if (liveState === 'reading') return { key: 'reading', label: t('state.reading'), active: true }
  if (inFlight > 0) return { key: 'generating', label: t('state.running'), active: true }
  if (!isLoaded.value || liveState === 'unloaded') {
    return { key: 'unloaded', label: t('state.unloaded'), active: false }
  }
  return { key: 'idle', label: t('state.idle'), active: false }
})

// ==================== NORMALIZED REQUESTS ====================
const normalizedRequests = computed(() => {
  void resolvedLocale.value
  const mReqs = metrics.value?.requests
  if (Array.isArray(mReqs) && mReqs.length > 0) {
    return mReqs.map((r, idx) => {
      const promptTokens = typeof r.prompt_tokens === 'number' ? r.prompt_tokens : null
      const reused = typeof r.reused === 'number' ? r.reused : null
      const fresh = promptTokens != null ? Math.max(0, promptTokens - (reused || 0)) : null
      const prefillTokS =
        fresh != null && fresh > 0 && typeof r.prompt_ms === 'number' && r.prompt_ms > 0
          ? fresh / (r.prompt_ms / 1000)
          : null
      const decodeTokS = typeof r.decode_tok_s === 'number' ? r.decode_tok_s : null
      const reusePct =
        promptTokens != null && promptTokens > 0 && reused != null
          ? Math.min(100, (reused / promptTokens) * 100)
          : null
      const hitPct = typeof r.hit_rate === 'number' ? r.hit_rate * 100 : null
      const draftPct =
        typeof r.drafts_offered === 'number' &&
        r.drafts_offered > 0 &&
        typeof r.drafts_accepted === 'number'
          ? Math.min(100, (r.drafts_accepted / r.drafts_offered) * 100)
          : null

      const finish = r.finish || 'stop'
      const statusMap = {
        stop: { kind: 'ok', text: t('table.statusOk') },
        length: { kind: 'ok', text: t('table.statusLength') },
        cancel: { kind: 'warn', text: t('table.statusCancel') },
        disconnect: { kind: 'warn', text: t('table.statusDisconnect') },
        timeout: { kind: 'warn', text: t('table.statusTimeout') },
        error: { kind: 'err', text: t('table.statusErr') },
      }
      const st = statusMap[finish] || { kind: 'ok', text: finish }

      return {
        key: r.id != null ? `m-${r.id}` : `m-${r.time}-${idx}`,
        time: r.time || 0,
        timeStr: formatUnixTime(r.time),
        promptTokens,
        reused,
        reusePct,
        outputTokens: typeof r.output_tokens === 'number' ? r.output_tokens : null,
        prefillTokS,
        decodeTokS,
        hitPct,
        pcieSharePct: typeof r.pcie_share === 'number' ? r.pcie_share * 100 : null,
        draftPct,
        durationS: typeof r.duration_s === 'number' ? r.duration_s : null,
        statusKind: st.kind,
        statusText: st.text,
        isLongCtx: promptTokens != null && promptTokens >= 32768,
      }
    })
  }

  const aReqs = apiRequests.value
  if (Array.isArray(aReqs) && aReqs.length > 0) {
    return aReqs.map((r, idx) => {
      const tm = r.timings || {}
      const promptTokens =
        r.usage?.prompt_tokens ??
        r.usage?.input_tokens ??
        (tm.prompt_n != null ? (tm.prompt_n || 0) + (tm.cache_n || 0) : null)
      const reused = typeof tm.cache_n === 'number' ? tm.cache_n : null
      const reusePct =
        promptTokens != null && promptTokens > 0 && reused != null
          ? Math.min(100, (reused / promptTokens) * 100)
          : null
      const draftPct =
        typeof tm.draft_n === 'number' && tm.draft_n > 0 && typeof tm.draft_n_accepted === 'number'
          ? Math.min(100, (tm.draft_n_accepted / tm.draft_n) * 100)
          : null
      const stateKind = r.state === 'error' ? 'err' : r.state === 'completed' ? 'ok' : 'warn'
      const stateText =
        r.state === 'completed'
          ? t('table.statusOk')
          : r.state === 'error'
            ? t('table.statusErr')
            : r.state || t('table.statusRunning')
      return {
        key: r.id || `a-${idx}`,
        time: r.started_at || 0,
        timeStr: formatUnixTime(r.started_at),
        promptTokens,
        reused,
        reusePct,
        outputTokens: r.usage?.completion_tokens ?? r.usage?.output_tokens ?? tm.predicted_n ?? null,
        prefillTokS: typeof tm.prompt_per_second === 'number' ? tm.prompt_per_second : null,
        decodeTokS: typeof tm.predicted_per_second === 'number' ? tm.predicted_per_second : null,
        hitPct: null,
        pcieSharePct: null,
        draftPct,
        durationS: typeof r.wallclock_s === 'number' ? r.wallclock_s : null,
        statusKind: stateKind,
        statusText: stateText,
        isLongCtx: promptTokens != null && promptTokens >= 32768,
      }
    })
  }

  return []
})

// ==================== KPI CARDS ====================
const totalsRequests = computed(() => {
  return (
    metrics.value?.totals?.requests ??
    status.value?.activity?.requests ??
    normalizedRequests.value.length
  )
})

const speedCard = computed(() => {
  void resolvedLocale.value
  const live = metrics.value?.live
  const totals = metrics.value?.totals
  const lastTimings = status.value?.last_timings
  const latest = normalizedRequests.value.find((r) => r.decodeTokS != null)

  let decode = null
  let modeLabel = 'Decode'
  if (live?.state === 'generating' && typeof live.tok_s === 'number') {
    decode = live.tok_s
    modeLabel = t('kpi.decodeLive')
  } else if (
    totals &&
    totals.decode_ms > 0 &&
    totals.output_tokens > Math.max(1, totals.requests || 0)
  ) {
    decode = totals.output_tokens / (totals.decode_ms / 1000)
    modeLabel = t('kpi.decodeAvg')
  } else if (latest?.decodeTokS != null) {
    decode = latest.decodeTokS
    modeLabel = t('kpi.decodeLast')
  } else if (typeof lastTimings?.predicted_per_second === 'number') {
    decode = lastTimings.predicted_per_second
    modeLabel = t('kpi.decodeLast')
  }

  let prefill = null
  if (live && live.state !== 'idle' && typeof live.prefill_tok_s_mean === 'number') {
    prefill = live.prefill_tok_s_mean
  } else if (totals && totals.prompt_ms > 0 && totals.prompt_tokens - (totals.reused || 0) > 0) {
    prefill = (totals.prompt_tokens - (totals.reused || 0)) / (totals.prompt_ms / 1000)
  } else if (latest?.prefillTokS != null) {
    prefill = latest.prefillTokS
  } else if (typeof lastTimings?.prompt_per_second === 'number') {
    prefill = lastTimings.prompt_per_second
  }

  return {
    modeLabel,
    decodeDisplay: decode != null ? fmtNum(decode, 1) : '—',
    prefillDisplay: prefill != null ? fmtNum(prefill, 0) : null,
  }
})

const vramCard = computed(() => {
  void resolvedLocale.value
  const hw = metrics.value?.hardware || {}
  const gpu = status.value?.machine?.gpu || null
  const eng = metrics.value?.engine || {}

  const usedGib =
    typeof hw.gpu_mem_used === 'number'
      ? hw.gpu_mem_used / 1073741824
      : typeof gpu?.used_mib === 'number'
        ? gpu.used_mib / 1024
        : null
  const totalGib =
    typeof hw.gpu_mem_total === 'number'
      ? hw.gpu_mem_total / 1073741824
      : typeof gpu?.total_mib === 'number'
        ? gpu.total_mib / 1024
        : null

  const pct = usedGib != null && totalGib ? Math.min(100, (usedGib / totalGib) * 100) : null

  let expertText = ''
  if (eng.expert_slots > 0 && eng.experts > 0) {
    const share = Math.min(100, (100 * eng.expert_slots) / eng.experts)
    expertText = t('kpi.expertResident', {
      slots: fmtInt(eng.expert_slots),
      total: fmtInt(eng.experts),
      pct: fmtNum(share, 0),
    })
  } else if (eng.expert_slots > 0) {
    expertText = t('kpi.expertCache', { slots: fmtInt(eng.expert_slots) })
  }

  return {
    visible: usedGib != null || totalGib != null || Boolean(expertText),
    usedDisplay: usedGib != null ? fmtNum(usedGib, 1) : '—',
    totalDisplay: totalGib != null ? fmtNum(totalGib, 0) : '—',
    pct,
    expertText,
  }
})

const ramCard = computed(() => {
  const hw = metrics.value?.hardware || {}
  const ram = status.value?.machine?.ram || null

  const usedGib =
    typeof hw.ram_used === 'number'
      ? hw.ram_used / 1073741824
      : typeof ram?.used_gib === 'number'
        ? ram.used_gib
        : null
  const totalGib =
    typeof hw.ram_total === 'number'
      ? hw.ram_total / 1073741824
      : typeof ram?.total_gib === 'number'
        ? ram.total_gib
        : null

  const pct = usedGib != null && totalGib ? Math.min(100, (usedGib / totalGib) * 100) : null
  const freeGib = usedGib != null && totalGib != null ? Math.max(0, totalGib - usedGib) : null

  return {
    visible: usedGib != null && totalGib != null,
    usedDisplay: usedGib != null ? fmtNum(usedGib, 1) : '—',
    totalDisplay: totalGib != null ? fmtNum(totalGib, 0) : '—',
    freeDisplay: freeGib != null ? fmtNum(freeGib, 1) : '—',
    pct,
  }
})

const cacheCard = computed(() => {
  void resolvedLocale.value
  const eng = metrics.value?.engine || {}
  const totals = metrics.value?.totals || {}
  const hitRows = normalizedRequests.value.filter((r) => r.hitPct != null)
  const latestHit = hitRows.length ? hitRows[0].hitPct : null
  const avgHit = hitRows.length
    ? hitRows.slice(0, 20).reduce((acc, r) => acc + r.hitPct, 0) / Math.min(20, hitRows.length)
    : null

  const kvReusePct =
    totals.prompt_tokens > 0 && typeof totals.reused === 'number'
      ? Math.min(100, (totals.reused / totals.prompt_tokens) * 100)
      : null

  const kvMap = { int8: 'KV 8-bit', q4_0: 'KV 4-bit', fp16: 'KV FP16' }
  const kvBadge = eng.kv ? kvMap[eng.kv] || `KV ${eng.kv}` : ''

  const hasExpertHit = latestHit != null
  const primaryVal = hasExpertHit ? latestHit : kvReusePct

  let secondaryText = ''
  if (hasExpertHit && kvReusePct != null) {
    secondaryText = t('kpi.kvReuse', { pct: fmtNum(kvReusePct, 1) })
  } else if (hasExpertHit && avgHit != null) {
    secondaryText = t('kpi.recent20Avg', { pct: fmtNum(avgHit, 1) })
  } else if (eng.kv_resident) {
    secondaryText = t('kpi.kvResidentLayer', { n: fmtTokens(eng.kv_resident) })
  } else if (eng.kv) {
    secondaryText = t('kpi.kvAllVram')
  }

  let tertiaryText = ''
  if (hasExpertHit && hitRows[0]?.pcieSharePct > 0) {
    tertiaryText = `+${fmtNum(hitRows[0].pcieSharePct, 1)}% PCIe`
  } else if (eng.kv_resident && hasExpertHit) {
    tertiaryText = t('kpi.kvResident', { n: fmtTokens(eng.kv_resident) })
  }

  return {
    visible: hasExpertHit || kvReusePct != null || Boolean(eng.kv),
    title: hasExpertHit ? t('kpi.expertHit') : t('kpi.kvReuseTitle'),
    kvBadge,
    primaryValue: primaryVal != null ? fmtNum(primaryVal, 1) : '—',
    secondaryText,
    tertiaryText,
  }
})

const convCacheCard = computed(() => {
  void resolvedLocale.value
  const cc = metrics.value?.conversation_cache || null
  if (!cc) {
    return { visible: false, badge: '', primaryValue: '—', unit: '', pct: null, line1: '', line2: '' }
  }

  const parked = Number(cc.parked || 0)
  const slots = typeof cc.slots === 'number' && cc.slots > 0 ? cc.slots : null
  const bytesGib = typeof cc.bytes === 'number' && cc.bytes > 0 ? cc.bytes / 1073741824 : 0
  const budgetGib = typeof cc.budget_mib === 'number' && cc.budget_mib > 0 ? cc.budget_mib / 1024 : null
  const restores = Number(cc.restores || 0)
  const parks = Number(cc.parks || 0)
  const evictions = Number(cc.evictions || 0)
  const reusedTokens = Number(cc.reused_tokens || 0)

  const badge = slots
    ? t('kpi.convParkedOf', { n: parked, max: slots })
    : parked > 0
      ? t('kpi.convParked', { n: parked })
      : ''

  let primaryValue = '0'
  let unit = t('kpi.convUnitSessions')
  let pct = null

  if (budgetGib) {
    primaryValue = fmtNum(bytesGib, 1)
    unit = `/ ${fmtNum(budgetGib, 1)} GiB`
    pct = Math.min(100, (bytesGib / budgetGib) * 100)
  } else if (bytesGib > 0) {
    primaryValue = fmtNum(bytesGib, 2)
    unit = 'GiB'
  } else if (parked > 0) {
    primaryValue = fmtInt(parked)
    unit = t('kpi.convUnitSessions')
  } else if (reusedTokens > 0) {
    primaryValue = fmtTokens(reusedTokens)
    unit = 'tokens'
  }

  const line1 =
    parks > 0 || restores > 0
      ? `${t('kpi.convRestores', { restores: fmtInt(restores), parks: fmtInt(parks) })}${evictions > 0 ? ` · ${t('kpi.convEvictions', { n: fmtInt(evictions) })}` : ''}`
      : t('kpi.convIdle')
  const line2 = reusedTokens > 0 ? t('kpi.convReusedTotal', { n: fmtTokens(reusedTokens) }) : ''

  return {
    visible: Boolean(cc.enabled || parked > 0 || parks > 0 || restores > 0 || reusedTokens > 0),
    badge,
    primaryValue,
    unit,
    pct,
    line1,
    line2,
  }
})

const draftCard = computed(() => {
  void resolvedLocale.value
  const eng = metrics.value?.engine || {}
  const totals = metrics.value?.totals || {}
  const lastTimings = status.value?.last_timings

  const offered = totals.drafts_offered ?? lastTimings?.draft_n ?? 0
  const accepted = totals.drafts_accepted ?? lastTimings?.draft_n_accepted ?? 0
  const hasDraftStats = offered > 0

  const draftingMode = eng.drafting || (eng.spec && eng.spec !== 'off' ? 'mtp' : null)
  const labelMap = {
    dflash2: 'DFlash2',
    dflash: 'DFlash',
    mtp: 'MTP',
    off: t('kpi.draftOff'),
  }
  const engineTag = draftingMode
    ? labelMap[String(draftingMode).toLowerCase()] || String(draftingMode).toUpperCase()
    : hasDraftStats
      ? 'Speculative'
      : t('kpi.draftOff')

  const acceptRate = hasDraftStats ? Math.min(100, (accepted / offered) * 100) : null

  return {
    visible: hasDraftStats || (draftingMode != null && draftingMode !== 'off'),
    engineTag,
    acceptRateDisplay: acceptRate != null ? fmtNum(acceptRate, 1) : '—',
    detailText: hasDraftStats
      ? t('kpi.draftDetail', { acc: fmtTokens(accepted), off: fmtTokens(offered) })
      : eng.drafting_note || t('kpi.draftReady'),
  }
})
</script>

<style scoped>
.monitor-container {
  max-width: 1680px;
  padding-bottom: max(24px, env(safe-area-inset-bottom)) !important;
}

@media (max-width: 599px) {
  .monitor-container {
    padding-top: 12px !important;
    padding-left: 12px !important;
    padding-right: 12px !important;
  }
}
</style>
