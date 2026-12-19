<template>
  <v-card class="m3-card-xl state-card px-6 py-5" :class="{ 'is-active': workState.active }">
    <!-- Header: Title + Complete 6-State Badge Strip -->
    <div class="d-flex align-center justify-space-between flex-wrap ga-3">
      <div class="d-flex align-center ga-2">
        <v-icon :icon="mdiPulse" size="21" :color="workState.iconColor" class="state-card-icon" />
        <span class="m3-title-md">{{ t('work.cardTitle') }}</span>
      </div>

      <!-- Transient alerts only (Loading / Unloading / Unloaded / Special Phase / Queued / Error); per-slot chips live inside each Slot panel -->
      <TransitionGroup
        v-if="transientBadges.length"
        name="badge-fade"
        tag="div"
        class="state-badges"
        role="status"
        aria-live="polite"
      >
        <span
          v-for="b in transientBadges"
          :key="b.key"
          class="state-badge is-lit"
          :class="`tone-${b.tone}`"
        >
          <span class="status-dot" :class="{ pulse: b.pulse }"></span>
          <span>{{ b.label }}</span>
        </span>
      </TransitionGroup>
    </div>

    <!-- Multi-Slot Concurrent View (when loaded & batch slots > 1) -->
    <div v-if="showSlotGrid" class="slots-grid mt-4">
      <div
        v-for="sl in slotPanels"
        :key="sl.id"
        class="slot-panel"
        :class="{
          'slot-panel-active': sl.active && sl.tone !== 'info',
          'slot-panel-reading': sl.active && sl.tone === 'info',
        }"
      >
        <div class="d-flex align-center justify-space-between flex-wrap ga-2 mb-2">
          <div class="d-flex align-center ga-2">
            <span class="slot-id-badge mono">Slot {{ sl.id }}</span>
            <span class="slot-state-pill" :class="`tone-${sl.tone}`">
              <span class="status-dot" :class="{ pulse: sl.active }"></span>
              <span>{{ sl.stateLabel }}</span>
            </span>
            <v-chip v-if="sl.solo" size="x-small" variant="tonal" color="tertiary">
              {{ t('work.soloMode') }}
            </v-chip>
          </div>

          <div class="d-flex align-center flex-wrap ga-2 tabular">
            <v-chip
              v-if="sl.tokS != null"
              size="x-small"
              variant="tonal"
              color="primary"
              class="font-weight-semibold"
            >
              {{ fmtNum(sl.tokS, 1) }} tok/s
            </v-chip>
            <span v-if="sl.elapsed != null" class="m3-label-md text-medium-emphasis">
              {{ fmtNum(sl.elapsed, 1) }} s
            </span>
          </div>
        </div>

        <div class="d-flex align-center justify-space-between flex-wrap ga-2 mb-3 m3-body-sm text-medium-emphasis tabular">
          <span>{{ sl.detail }}</span>
          <span v-if="sl.extra" class="m3-label-md">{{ sl.extra }}</span>
        </div>

        <v-progress-linear
          :model-value="sl.progress"
          :indeterminate="sl.indeterminate"
          :color="sl.barColor"
          bg-color="surface-bright"
          bg-opacity="1"
          height="6"
          rounded
        />
      </div>
    </div>

    <!-- Single-Slot / Global Status View (unloaded, loading, unloading, error, or 1-slot) -->
    <template v-else>
      <div class="d-flex align-center justify-space-between flex-wrap ga-3 mt-4 mb-4">
        <div class="d-flex align-center ga-2">
          <span class="m3-title-md work-headline">{{ workState.headline }}</span>
        </div>

        <div class="d-flex align-center flex-wrap ga-2 tabular">
          <v-chip
            v-if="workState.tokS != null"
            size="small"
            variant="tonal"
            color="primary"
            class="font-weight-semibold"
          >
            {{ fmtNum(workState.tokS, 1) }} tok/s
          </v-chip>
          <v-chip
            v-if="workState.tokensDetail"
            size="small"
            variant="flat"
            class="detail-chip"
          >
            {{ workState.tokensDetail }}
          </v-chip>
          <v-chip
            v-if="workState.reusedDetail"
            size="small"
            variant="flat"
            class="detail-chip"
          >
            {{ workState.reusedDetail }}
          </v-chip>
          <v-chip
            v-if="workState.queued > 0"
            size="small"
            variant="tonal"
            color="warning"
          >
            {{ t('kpi.queued', { n: workState.queued }) }}
          </v-chip>
          <v-chip
            v-if="workState.elapsed != null"
            size="small"
            variant="flat"
            class="detail-chip"
          >
            {{ fmtNum(workState.elapsed, 1) }} s
          </v-chip>
          <span v-if="!workState.hasTelemetryChips && workState.subtext" class="text-body-2 text-medium-emphasis">
            {{ workState.subtext }}
          </span>
        </div>
      </div>

      <v-progress-linear
        :model-value="workState.progress"
        :indeterminate="workState.indeterminate"
        :color="workState.barColor"
        bg-color="surface-bright"
        bg-opacity="1"
        height="8"
        rounded
        class="state-progress"
      />
    </template>
  </v-card>
</template>

<script setup>
import { computed } from 'vue'
import { mdiPulse } from '@mdi/js'
import { fmtNum, fmtTokens } from '../utils/format.js'
import { useI18n } from '../composables/useI18n.js'

const { t, resolvedLocale } = useI18n()

const props = defineProps({
  live: { type: Object, default: () => ({}) },
  inFlight: { type: Number, default: 0 },
  connected: { type: Boolean, required: true },
  isLoaded: { type: Boolean, required: true },
  modelOp: { type: String, default: null }, // null | 'load' | 'unload'
  errorMsg: { type: String, default: '' },
})

const specialPhase = computed(() => {
  const phase = String(props.live?.phase || '').toLowerCase()
  if (phase === 'generating an image') return 'image'
  if (phase === 'saving the session') return 'saving'
  if (phase === 'restoring a session') return 'restoring'
  return null
})

const effectiveState = computed(() => {
  if (!props.connected || props.errorMsg) return 'error'
  if (props.modelOp === 'load') return 'loading'
  if (props.modelOp === 'unload') return 'unloading'

  const live = props.live || {}
  const s = live.state
  // Auto-load detection (matches Strata serve/web/app.js):
  // When an API request arrives while unloaded, live.state remains 'unloaded' until the engine finishes starting.
  if (
    (s === 'unloaded' || (!s && !props.isLoaded)) &&
    (props.inFlight > 0 || (live.queued ?? 0) > 0) &&
    specialPhase.value !== 'image'
  ) {
    return 'loading'
  }

  if (specialPhase.value) return specialPhase.value
  if (s === 'reading' || s === 'generating' || s === 'unloaded' || s === 'idle') return s
  return props.isLoaded ? 'idle' : 'unloaded'
})

// Build per-slot panels when Strata is running with --batch N (live.slots)
const slotPanels = computed(() => {
  void resolvedLocale.value
  const live = props.live || {}
  const rawSlots = Array.isArray(live.slots) ? live.slots : []
  if (rawSlots.length <= 1) return []

  // When a single request runs on Strata's solo fast-path (live is reading/generating while batch slots report idle), reflect it on Slot 0
  const soloActive =
    !specialPhase.value &&
    (live.state === 'reading' || live.state === 'generating') &&
    rawSlots.every((x) => x.state === 'idle')

  const isThinking = String(live.phase || '').toLowerCase() === 'thinking'

  return rawSlots.map((sl, idx) => {
    const isSoloSlot = soloActive && idx === 0
    if (isSoloSlot) {
      if (live.state === 'reading') {
        const read = live.prompt_read ?? 0
        const total = live.prompt_total || live.prompt_tokens || 0
        const pct = total > 0 ? Math.min(100, (100 * read) / total) : 0
        return {
          id: sl.slot,
          active: true,
          solo: true,
          tone: 'info',
          barColor: 'tertiary',
          stateLabel: t('state.reading'),
          tokS: live.prefill_tok_s_mean,
          elapsed: live.elapsed_s,
          detail:
            total > 0
              ? `${fmtTokens(read)} / ${fmtTokens(total)} tokens (${fmtNum(pct, 0)}%)`
              : `${fmtTokens(live.prompt_tokens || 0)} tokens`,
          extra: live.reused > 0 ? t('work.reusedChip', { n: fmtTokens(live.reused) }) : '',
          progress: pct,
          indeterminate: total <= 0,
        }
      }
      const gen = live.generated ?? 0
      const max = live.max_tokens || 0
      const pct = max > 0 ? Math.min(100, (100 * gen) / max) : 0
      return {
        id: sl.slot,
        active: true,
        solo: true,
        tone: 'primary',
        barColor: 'primary',
        stateLabel: isThinking ? t('state.thinking') : t('state.generating'),
        tokS: live.tok_s ?? live.tok_s_mean,
        elapsed: live.elapsed_s,
        detail: `${t('live.generated', { n: fmtTokens(gen) })}${max > 0 ? ` / ${fmtTokens(max)}` : ''} tokens`,
        extra: live.reused > 0 ? t('work.reusedChip', { n: fmtTokens(live.reused) }) : '',
        progress: pct,
        indeterminate: max <= 0,
      }
    }

    if (sl.state === 'reading') {
      const read = sl.prompt_read ?? 0
      const total = sl.prompt_tokens || 0
      const pct = total > 0 ? Math.min(100, (100 * read) / total) : 0
      return {
        id: sl.slot,
        active: true,
        solo: false,
        tone: 'info',
        barColor: 'tertiary',
        stateLabel: t('state.reading'),
        tokS: null,
        elapsed: sl.elapsed_s,
        detail:
          total > 0
            ? `${fmtTokens(read)} / ${fmtTokens(total)} tokens (${fmtNum(pct, 0)}%)`
            : t('live.prefillTitle'),
        extra: '',
        progress: pct,
        indeterminate: total <= 0,
      }
    }

    if (sl.state === 'decoding' || sl.state === 'generating') {
      const gen = sl.generated ?? 0
      const singleActiveSlot = rawSlots.filter((x) => x.state !== 'idle').length === 1
      return {
        id: sl.slot,
        active: true,
        solo: false,
        tone: 'primary',
        barColor: 'primary',
        stateLabel: singleActiveSlot && isThinking ? t('state.thinking') : t('state.generating'),
        tokS: sl.tok_s,
        elapsed: sl.elapsed_s,
        detail: `${t('live.generated', { n: fmtTokens(gen) })} tokens`,
        extra: sl.prompt_tokens ? `Prompt ${fmtTokens(sl.prompt_tokens)}` : '',
        progress: 0,
        indeterminate: true,
      }
    }

    // idle slot
    const held = sl.held_tokens ?? 0
    return {
      id: sl.slot,
      active: false,
      solo: false,
      tone: 'success',
      barColor: 'success',
      stateLabel: t('state.idle'),
      tokS: null,
      elapsed: null,
      detail: held > 0 ? t('work.slotHeld', { n: fmtTokens(held) }) : t('work.slotWaiting'),
      extra: '',
      progress: 0,
      indeterminate: false,
    }
  })
})

const showSlotGrid = computed(() => {
  const st = effectiveState.value
  return (
    slotPanels.value.length > 1 &&
    (st === 'idle' || st === 'reading' || st === 'generating')
  )
})

const transientBadges = computed(() => {
  void resolvedLocale.value
  const st = effectiveState.value
  const live = props.live || {}
  const badges = []

  if (st === 'error') {
    badges.push({ key: 'error', label: t('state.error'), tone: 'error', pulse: false })
    return badges
  }
  if (st === 'loading') {
    badges.push({ key: 'loading', label: t('model.loading'), tone: 'primary', pulse: true })
  } else if (st === 'unloading') {
    badges.push({ key: 'unloading', label: t('model.unloading'), tone: 'warning', pulse: true })
  } else if (st === 'unloaded') {
    badges.push({ key: 'unloaded', label: t('state.unloaded'), tone: 'neutral', pulse: false })
  } else if (st === 'image') {
    badges.push({ key: 'image', label: t('state.generatingImage'), tone: 'info', pulse: true })
  } else if (st === 'saving') {
    badges.push({ key: 'saving', label: t('state.savingSession'), tone: 'info', pulse: true })
  } else if (st === 'restoring') {
    badges.push({ key: 'restoring', label: t('state.restoringSession'), tone: 'info', pulse: true })
  }

  const queued = (live.queued ?? 0) + (live.waiting ?? 0)
  if (queued > 0 && st !== 'loading' && st !== 'unloading') {
    badges.push({ key: 'queued', label: t('kpi.queued', { n: queued }), tone: 'warning', pulse: true })
  }
  return badges
})

const workState = computed(() => {
  void resolvedLocale.value
  const st = effectiveState.value
  const live = props.live || {}
  const queued = live.queued ?? 0
  const anySlotActive = slotPanels.value.some((s) => s.active)

  if (st === 'error') {
    return {
      active: false,
      iconColor: 'error',
      barColor: 'error',
      phaseLabel: '',
      headline: t('work.errorHeadline'),
      subtext: props.errorMsg || t('errors.disconnected'),
      tokS: null,
      tokensDetail: '',
      reusedDetail: '',
      queued: 0,
      elapsed: null,
      progress: 0,
      indeterminate: false,
      hasTelemetryChips: false,
    }
  }

  if (st === 'loading') {
    return {
      active: true,
      iconColor: 'primary',
      barColor: 'primary',
      phaseLabel: t('model.loading'),
      headline: t('work.loadingHeadline'),
      subtext: t('work.loadingSub'),
      tokS: null,
      tokensDetail: '',
      reusedDetail: '',
      queued: 0,
      elapsed: null,
      progress: 0,
      indeterminate: true,
      hasTelemetryChips: false,
    }
  }

  if (st === 'unloading') {
    return {
      active: true,
      iconColor: 'warning',
      barColor: 'warning',
      phaseLabel: t('model.unloading'),
      headline: t('work.unloadingHeadline'),
      subtext: t('work.unloadingSub'),
      tokS: null,
      tokensDetail: '',
      reusedDetail: '',
      queued: 0,
      elapsed: null,
      progress: 0,
      indeterminate: true,
      hasTelemetryChips: false,
    }
  }

  if (st === 'image' || st === 'saving' || st === 'restoring') {
    const headline =
      st === 'image'
        ? t('work.imageHeadline')
        : st === 'saving'
          ? t('work.savingHeadline')
          : t('work.restoringHeadline')
    return {
      active: true,
      iconColor: 'tertiary',
      barColor: 'tertiary',
      phaseLabel: '',
      headline,
      subtext: st === 'image' ? t('work.imageSub') : t('work.sessionSub'),
      tokS: null,
      tokensDetail: '',
      reusedDetail: '',
      queued,
      elapsed: live.elapsed_s,
      progress: 0,
      indeterminate: true,
      hasTelemetryChips: live.elapsed_s != null || queued > 0,
    }
  }

  if (st === 'reading') {
    const read = live.prompt_read ?? 0
    const total = live.prompt_total || live.prompt_tokens || 0
    const pct = total > 0 ? Math.min(100, (100 * read) / total) : 0
    const tokensDetail =
      total > 0
        ? `${fmtTokens(read)} / ${fmtTokens(total)} tokens (${fmtNum(pct, 0)}%)`
        : live.prompt_tokens
          ? `${fmtTokens(live.prompt_tokens)} tokens`
          : ''
    const reusedDetail = live.reused > 0 ? t('work.reusedChip', { n: fmtTokens(live.reused) }) : ''
    return {
      active: true,
      iconColor: 'tertiary',
      barColor: 'tertiary',
      phaseLabel: 'Prefill',
      headline: t('live.prefillTitle'),
      subtext: '',
      tokS: live.prefill_tok_s_mean,
      tokensDetail,
      reusedDetail,
      queued,
      elapsed: live.elapsed_s,
      progress: pct,
      indeterminate: total <= 0,
      hasTelemetryChips: Boolean(live.prefill_tok_s_mean != null || tokensDetail || reusedDetail || queued > 0 || live.elapsed_s != null),
    }
  }

  if (st === 'generating') {
    const gen = live.generated ?? 0
    const max = live.max_tokens || 0
    const pct = max > 0 ? Math.min(100, (100 * gen) / max) : 0
    const phaseRaw = live.phase ? String(live.phase) : ''
    const phaseLabel = phaseRaw ? phaseRaw[0].toUpperCase() + phaseRaw.slice(1) : 'Decode'
    const tokensDetail = `${t('live.generated', { n: fmtTokens(gen) })}${max > 0 ? ` / ${fmtTokens(max)}` : ''} tokens`
    const reusedDetail = live.reused > 0 ? t('work.reusedChip', { n: fmtTokens(live.reused) }) : ''
    return {
      active: true,
      iconColor: 'primary',
      barColor: 'primary',
      phaseLabel,
      headline: t('live.decodeTitle'),
      subtext: '',
      tokS: live.tok_s ?? live.tok_s_mean,
      tokensDetail,
      reusedDetail,
      queued,
      elapsed: live.elapsed_s,
      progress: pct,
      indeterminate: max <= 0,
      hasTelemetryChips: true,
    }
  }

  if (st === 'unloaded') {
    return {
      active: false,
      iconColor: 'secondary',
      barColor: 'secondary',
      phaseLabel: '',
      headline: t('work.unloadedHeadline'),
      subtext: t('work.unloadedSub'),
      tokS: null,
      tokensDetail: '',
      reusedDetail: '',
      queued,
      elapsed: null,
      progress: 0,
      indeterminate: false,
      hasTelemetryChips: queued > 0,
    }
  }

  return {
    active: anySlotActive,
    iconColor: anySlotActive ? 'primary' : 'success',
    barColor: anySlotActive ? 'primary' : 'success',
    phaseLabel: '',
    headline: t('work.idleHeadline'),
    subtext: t('work.idleSub'),
    tokS: null,
    tokensDetail: '',
    reusedDetail: '',
    queued,
    elapsed: null,
    progress: 0,
    indeterminate: false,
    hasTelemetryChips: queued > 0,
  }
})
</script>

<style scoped>
.state-card {
  transition: background-color 340ms cubic-bezier(0.2, 0, 0, 1),
    box-shadow 340ms cubic-bezier(0.2, 0, 0, 1);
}

.state-card-icon {
  transition: color 320ms cubic-bezier(0.2, 0, 0, 1);
}

.state-card.is-active {
  background-color: color-mix(in srgb, var(--m3-primary-container) 34%, var(--m3-surface-container)) !important;
}

.state-badges {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 8px;
}

.badge-fade-enter-active,
.badge-fade-leave-active {
  transition: opacity 240ms cubic-bezier(0.2, 0, 0, 1),
    transform 240ms cubic-bezier(0.2, 0, 0, 1);
}

.badge-fade-enter-from,
.badge-fade-leave-to {
  opacity: 0;
  transform: scale(0.92);
}

.state-badge {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  height: 28px;
  padding: 0 13px;
  border-radius: 9999px;
  font-size: 12.5px;
  font-weight: 500;
  background: var(--m3-surface-high);
  color: var(--m3-on-surface-variant);
  opacity: 0.52;
  transition: opacity 260ms cubic-bezier(0.2, 0, 0, 1),
    background-color 320ms cubic-bezier(0.2, 0, 0, 1),
    color 320ms cubic-bezier(0.2, 0, 0, 1);
}

.state-badge.is-lit {
  opacity: 1;
  font-weight: 600;
}

.state-badge.is-lit.tone-success,
.slot-state-pill.tone-success {
  background: var(--m3-success-container);
  color: var(--m3-on-success-container);
}

.state-badge.is-lit.tone-neutral {
  background: var(--m3-surface-highest);
  color: var(--m3-on-surface);
}

.state-badge.is-lit.tone-info,
.slot-state-pill.tone-info {
  background: var(--m3-tertiary-container);
  color: var(--m3-on-tertiary-container);
}

.state-badge.is-lit.tone-primary,
.slot-state-pill.tone-primary {
  background: var(--m3-primary-container);
  color: var(--m3-on-primary-container);
}

.state-badge.is-lit.tone-warning {
  background: var(--m3-warning-container);
  color: var(--m3-on-warning-container);
}

.state-badge.is-lit.tone-error {
  background: var(--m3-error-container);
  color: var(--m3-on-error-container);
}

/* Multi-Slot Concurrent Panels */
.slots-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
  gap: 12px;
}

.slot-panel {
  padding: 14px 16px;
  border-radius: 18px;
  background: var(--m3-surface-low);
  border: 1px solid color-mix(in srgb, var(--m3-outline-variant) 35%, transparent);
  transition: background-color 340ms cubic-bezier(0.2, 0, 0, 1),
    border-color 340ms cubic-bezier(0.2, 0, 0, 1);
}

.slot-panel-active {
  background: color-mix(in srgb, var(--m3-primary-container) 28%, var(--m3-surface-low));
  border-color: color-mix(in srgb, var(--m3-primary) 45%, transparent);
}

.slot-panel-reading {
  background: color-mix(in srgb, var(--m3-tertiary-container) 28%, var(--m3-surface-low));
  border-color: color-mix(in srgb, var(--m3-tertiary) 45%, transparent);
}

.slot-id-badge {
  font-size: 13px;
  font-weight: 600;
  color: var(--m3-on-surface);
  transition: color 300ms cubic-bezier(0.2, 0, 0, 1);
}

.slot-state-pill {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  height: 22px;
  padding: 0 9px;
  border-radius: 9999px;
  font-size: 11.5px;
  font-weight: 600;
  transition: background-color 320ms cubic-bezier(0.2, 0, 0, 1),
    color 320ms cubic-bezier(0.2, 0, 0, 1);
}

.work-headline {
  letter-spacing: -0.01em;
}

.detail-chip {
  background: var(--m3-surface-high) !important;
  color: var(--m3-on-surface) !important;
}

.state-progress {
  border-radius: 9999px;
}

@media (max-width: 599px) {
  .state-card {
    padding: 16px !important;
  }
  .slots-grid {
    grid-template-columns: 1fr;
  }
  .state-badges {
    flex-wrap: nowrap;
    overflow-x: auto;
    max-width: 100%;
    scrollbar-width: none;
    padding-bottom: 2px;
  }
  .state-badges::-webkit-scrollbar {
    display: none;
  }
  .state-badge {
    flex-shrink: 0;
  }
}
</style>
