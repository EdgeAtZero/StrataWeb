<template>
  <section class="kpi-strip" :style="{ '--kpi-count': visibleCount }">
    <!-- 1. Inference Speed -->
    <v-card class="m3-card-primary pa-4 d-flex flex-column justify-space-between">
      <div class="d-flex align-center justify-space-between ga-1">
        <div class="d-flex align-center ga-2">
          <v-icon :icon="mdiSpeedometer" size="17" class="opacity-85" />
          <span class="text-body-2 font-weight-medium opacity-90">{{ t('kpi.speed') }}</span>
        </div>
        <v-chip size="x-small" variant="tonal" class="primary-inner-chip">
          {{ speedCard.modeLabel }}
        </v-chip>
      </div>

      <div class="d-flex align-baseline ga-2 my-2 tabular">
        <span class="kpi-figure">{{ speedCard.decodeDisplay }}</span>
        <span class="text-caption opacity-85">tok/s</span>
      </div>

      <div class="kpi-sub tabular opacity-90">
        <div v-if="speedCard.prefillDisplay != null">
          Prefill <strong>{{ speedCard.prefillDisplay }}</strong> tok/s
        </div>
        <div v-else class="opacity-70">{{ t('kpi.waitingData') }}</div>
        <div v-if="totalsRequests > 0" class="opacity-80">
          {{ t('kpi.totalReqs', { n: fmtInt(totalsRequests) }) }}
        </div>
      </div>
    </v-card>

    <!-- 2. VRAM Usage -->
    <v-card v-if="vramCard.visible" class="m3-card pa-4 d-flex flex-column justify-space-between">
      <div class="d-flex align-center justify-space-between ga-1">
        <div class="d-flex align-center ga-2">
          <v-icon :icon="mdiExpansionCardVariant" size="17" color="primary" />
          <span class="text-body-2 font-weight-medium text-medium-emphasis">{{ t('kpi.vram') }}</span>
        </div>
        <v-chip v-if="vramCard.pct != null" size="x-small" variant="tonal" class="tabular">
          {{ fmtNum(vramCard.pct, 0) }}%
        </v-chip>
      </div>

      <div class="my-2">
        <div class="d-flex align-baseline ga-2 mb-2 tabular">
          <span class="kpi-figure">{{ vramCard.usedDisplay }}</span>
          <span class="text-caption text-medium-emphasis">/ {{ vramCard.totalDisplay }} GiB</span>
        </div>
        <v-progress-linear
          :model-value="vramCard.pct ?? 0"
          :color="vramCard.pct >= 95 ? 'error' : vramCard.pct >= 88 ? 'warning' : 'primary'"
          bg-color="surface-bright"
          bg-opacity="1"
          height="6"
          rounded
        />
      </div>

      <div class="kpi-sub text-medium-emphasis tabular">
        <div v-if="vramCard.expertText" class="text-truncate" :title="vramCard.expertText">
          {{ vramCard.expertText }}
        </div>
        <div v-else>{{ t('kpi.vramOk') }}</div>
      </div>
    </v-card>

    <!-- 3. System RAM Usage -->
    <v-card v-if="ramCard.visible" class="m3-card pa-4 d-flex flex-column justify-space-between">
      <div class="d-flex align-center justify-space-between ga-1">
        <div class="d-flex align-center ga-2">
          <v-icon :icon="mdiMemory" size="17" color="success" />
          <span class="text-body-2 font-weight-medium text-medium-emphasis">{{ t('kpi.ram') }}</span>
        </div>
        <v-chip v-if="ramCard.pct != null" size="x-small" variant="tonal" class="tabular">
          {{ fmtNum(ramCard.pct, 0) }}%
        </v-chip>
      </div>

      <div class="my-2">
        <div class="d-flex align-baseline ga-2 mb-2 tabular">
          <span class="kpi-figure">{{ ramCard.usedDisplay }}</span>
          <span class="text-caption text-medium-emphasis">/ {{ ramCard.totalDisplay }} GiB</span>
        </div>
        <v-progress-linear
          :model-value="ramCard.pct ?? 0"
          :color="ramCard.pct >= 92 ? 'error' : ramCard.pct >= 85 ? 'warning' : 'success'"
          bg-color="surface-bright"
          bg-opacity="1"
          height="6"
          rounded
        />
      </div>

      <div class="kpi-sub text-medium-emphasis tabular">
        <div>{{ t('kpi.ramFree') }} <strong class="text-high-emphasis">{{ ramCard.freeDisplay }}</strong> GiB</div>
      </div>
    </v-card>

    <!-- 4. Expert & KV Cache Hit Rate -->
    <v-card v-if="cacheCard.visible" class="m3-card pa-4 d-flex flex-column justify-space-between">
      <div class="d-flex align-center justify-space-between ga-1">
        <div class="d-flex align-center ga-2">
          <v-icon :icon="mdiDatabaseCheckOutline" size="17" color="primary" />
          <span class="text-body-2 font-weight-medium text-medium-emphasis">{{ cacheCard.title }}</span>
        </div>
        <v-chip v-if="cacheCard.kvBadge" size="x-small" variant="tonal">
          {{ cacheCard.kvBadge }}
        </v-chip>
      </div>

      <div class="d-flex align-baseline ga-1 my-2 tabular">
        <span class="kpi-figure">{{ cacheCard.primaryValue }}</span>
        <span v-if="cacheCard.primaryValue !== '—'" class="text-caption text-medium-emphasis">%</span>
      </div>

      <div class="kpi-sub text-medium-emphasis tabular">
        <div v-if="cacheCard.secondaryText">{{ cacheCard.secondaryText }}</div>
        <div v-else>{{ t('kpi.cacheStats') }}</div>
        <div v-if="cacheCard.tertiaryText" class="opacity-85">{{ cacheCard.tertiaryText }}</div>
      </div>
    </v-card>

    <!-- 5. Conversation Cache (replaces redundant Slots KPI) -->
    <v-card v-if="convCacheCard.visible" class="m3-card pa-4 d-flex flex-column justify-space-between">
      <div class="d-flex align-center justify-space-between ga-1">
        <div class="d-flex align-center ga-2">
          <v-icon :icon="mdiForumOutline" size="17" color="secondary" />
          <span class="text-body-2 font-weight-medium text-medium-emphasis">{{ t('kpi.convCache') }}</span>
        </div>
        <v-chip v-if="convCacheCard.badge" size="x-small" variant="tonal" class="tabular">
          {{ convCacheCard.badge }}
        </v-chip>
      </div>

      <div class="my-2">
        <div class="d-flex align-baseline ga-1.5 mb-2 tabular">
          <span class="kpi-figure">{{ convCacheCard.primaryValue }}</span>
          <span v-if="convCacheCard.unit" class="text-caption text-medium-emphasis">{{ convCacheCard.unit }}</span>
        </div>
        <v-progress-linear
          v-if="convCacheCard.pct != null"
          :model-value="convCacheCard.pct"
          color="secondary"
          bg-color="surface-bright"
          bg-opacity="1"
          height="6"
          rounded
        />
      </div>

      <div class="kpi-sub text-medium-emphasis tabular">
        <div v-if="convCacheCard.line1" class="text-truncate" :title="convCacheCard.line1">
          {{ convCacheCard.line1 }}
        </div>
        <div v-if="convCacheCard.line2" class="opacity-85 text-truncate" :title="convCacheCard.line2">
          {{ convCacheCard.line2 }}
        </div>
      </div>
    </v-card>

    <!-- 6. Drafting (DFlash2 / MTP) -->
    <v-card v-if="draftCard.visible" class="m3-card pa-4 d-flex flex-column justify-space-between">
      <div class="d-flex align-center justify-space-between ga-1">
        <div class="d-flex align-center ga-2">
          <v-icon :icon="mdiFlashOutline" size="17" color="tertiary" />
          <span class="text-body-2 font-weight-medium text-medium-emphasis">{{ t('kpi.draft') }}</span>
        </div>
        <v-chip size="x-small" variant="tonal" color="tertiary">
          {{ draftCard.engineTag }}
        </v-chip>
      </div>

      <div class="d-flex align-baseline ga-1 my-2 tabular">
        <span class="kpi-figure">{{ draftCard.acceptRateDisplay }}</span>
        <span v-if="draftCard.acceptRateDisplay !== '—'" class="text-caption text-medium-emphasis">%</span>
      </div>

      <div class="kpi-sub text-medium-emphasis tabular">
        <div class="text-truncate" :title="draftCard.detailText">{{ draftCard.detailText }}</div>
      </div>
    </v-card>
  </section>
</template>

<script setup>
import { computed } from 'vue'
import {
  mdiSpeedometer,
  mdiExpansionCardVariant,
  mdiMemory,
  mdiDatabaseCheckOutline,
  mdiForumOutline,
  mdiFlashOutline,
} from '@mdi/js'
import { fmtNum, fmtInt } from '../utils/format.js'
import { useI18n } from '../composables/useI18n.js'

const { t } = useI18n()

const props = defineProps({
  speedCard: { type: Object, required: true },
  totalsRequests: { type: Number, default: 0 },
  vramCard: { type: Object, required: true },
  ramCard: { type: Object, required: true },
  cacheCard: { type: Object, required: true },
  convCacheCard: { type: Object, required: true },
  draftCard: { type: Object, required: true },
})

const visibleCount = computed(() => {
  return (
    1 +
    (props.vramCard.visible ? 1 : 0) +
    (props.ramCard.visible ? 1 : 0) +
    (props.cacheCard.visible ? 1 : 0) +
    (props.convCacheCard.visible ? 1 : 0) +
    (props.draftCard.visible ? 1 : 0)
  )
})
</script>

<style scoped>
.kpi-strip {
  display: grid;
  grid-template-columns: repeat(var(--kpi-count, 6), minmax(0, 1fr));
  gap: 14px;
}

@media (max-width: 1359px) {
  .kpi-strip {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }
}

@media (max-width: 859px) {
  .kpi-strip {
    grid-template-columns: repeat(2, minmax(0, 1fr));
    gap: 10px;
  }
}

@media (max-width: 599px) {
  .kpi-strip :deep(.v-card) {
    padding: 14px !important;
    border-radius: 20px !important;
  }
  .kpi-figure {
    font-size: 23px;
  }
  .kpi-sub {
    font-size: 11.5px;
  }
}

@media (max-width: 340px) {
  .kpi-strip {
    grid-template-columns: 1fr;
  }
}

.kpi-figure {
  font-size: clamp(28px, 2.2vw, 34px);
  font-weight: 600;
  letter-spacing: -0.03em;
  line-height: 1.12;
}

.kpi-sub {
  display: flex;
  flex-direction: column;
  gap: 3px;
  font-size: 13px;
  line-height: 1.45;
}

.primary-inner-chip {
  background: rgba(255, 255, 255, 0.16) !important;
  color: inherit !important;
}
</style>
