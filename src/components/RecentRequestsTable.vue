<template>
  <v-card class="m3-card-xl pa-5 h-100 d-flex flex-column req-card">
    <!-- Header -->
    <div class="d-flex align-start justify-space-between flex-wrap ga-2 mb-3">
      <div>
        <h2 class="m3-title-lg">{{ t('table.title') }}</h2>
        <p class="m3-body-sm text-medium-emphasis mt-0.5">
          {{ t('table.sub', { n: recentRows.length }) }}
        </p>
      </div>
      <v-chip v-if="lastUpdated" size="small" variant="tonal" class="tabular">
        {{ paused ? t('app.paused') : t('app.synced') }} · {{ formatClock(lastUpdated) }}
      </v-chip>
    </div>

    <!-- Desktop / Tablet: Scrollbar-free Clean M3 Table -->
    <div class="table-frame flex-grow-1 desktop-table">
      <v-table density="comfortable" class="m3-table">
        <thead>
          <tr>
            <th>{{ t('table.colTime') }}</th>
            <th>{{ t('table.colCtx') }}</th>
            <th class="text-right">{{ t('table.colOut') }}</th>
            <th class="text-right">{{ t('table.colPrefill') }}</th>
            <th class="text-right">{{ t('table.colDecode') }}</th>
            <th v-if="flags.hasDraft" class="text-right">{{ t('table.colDraft') }}</th>
            <th v-if="flags.hasHit" class="text-right">{{ t('table.colHit') }}</th>
            <th class="text-right">{{ t('table.colDuration') }}</th>
            <th class="text-right">{{ t('table.colStatus') }}</th>
          </tr>
        </thead>
        <tbody>
          <tr v-if="recentRows.length === 0">
            <td :colspan="colSpan" class="text-center py-12 text-medium-emphasis">
              {{ t('table.empty') }}
            </td>
          </tr>
          <tr v-for="r in pagedRows" :key="r.key">
            <td class="mono text-medium-emphasis">{{ r.timeStr }}</td>
            <td>
              <div class="d-inline-flex align-center ga-2 tabular">
                <v-chip
                  size="x-small"
                  variant="tonal"
                  :color="r.isLongCtx ? 'tertiary' : 'secondary'"
                  :class="{ 'font-weight-semibold': r.isLongCtx }"
                >
                  {{ fmtTokens(r.promptTokens) }}
                </v-chip>

                <v-chip
                  v-if="r.reusePct != null"
                  size="x-small"
                  variant="flat"
                  class="reuse-chip"
                  :title="t('table.reuseTip', { n: fmtTokens(r.reused) })"
                >
                  {{ fmtNum(r.reusePct, 0) }}%
                </v-chip>
              </div>
            </td>
            <td class="text-right tabular">
              {{ r.outputTokens != null ? fmtTokens(r.outputTokens) : '—' }}
            </td>
            <td class="text-right tabular">
              <span v-if="r.prefillTokS != null">{{ fmtNum(r.prefillTokS, 0) }}</span>
              <span v-else class="text-medium-emphasis">—</span>
            </td>
            <td class="text-right tabular">
              <strong v-if="r.decodeTokS != null" class="text-primary">
                {{ fmtNum(r.decodeTokS, 1) }}
              </strong>
              <span v-else class="text-medium-emphasis">—</span>
            </td>
            <td v-if="flags.hasDraft" class="text-right tabular">
              <span v-if="r.draftPct != null">{{ fmtNum(r.draftPct, 0) }}%</span>
              <span v-else class="text-medium-emphasis">—</span>
            </td>
            <td v-if="flags.hasHit" class="text-right tabular">
              <span v-if="r.hitPct != null">{{ fmtNum(r.hitPct, 1) }}%</span>
              <span v-else class="text-medium-emphasis">—</span>
            </td>
            <td class="text-right tabular">
              {{ r.durationS != null ? `${fmtNum(r.durationS, 1)}s` : '—' }}
            </td>
            <td class="text-right">
              <v-chip
                size="x-small"
                variant="tonal"
                :color="r.statusKind === 'err' ? 'error' : r.statusKind === 'warn' ? 'warning' : 'success'"
              >
                {{ r.statusText }}
              </v-chip>
            </td>
          </tr>
        </tbody>
      </v-table>
    </div>

    <!-- Android Phone (< 680px): Native Material You Stacked Request Cards -->
    <div class="mobile-list flex-grow-1">
      <div v-if="recentRows.length === 0" class="mobile-empty text-medium-emphasis">
        {{ t('table.empty') }}
      </div>
      <div v-for="r in pagedRows" :key="`${r.key}-m`" class="mobile-req-item tabular">
        <div class="d-flex align-center justify-space-between ga-2 mb-1">
          <div class="d-flex align-center ga-2">
            <span class="mono text-medium-emphasis m3-label-md">{{ r.timeStr }}</span>
            <v-chip
              size="x-small"
              variant="tonal"
              :color="r.isLongCtx ? 'tertiary' : 'secondary'"
              :class="{ 'font-weight-semibold': r.isLongCtx }"
            >
              {{ fmtTokens(r.promptTokens) }}
            </v-chip>
            <v-chip v-if="r.reusePct != null" size="x-small" variant="flat" class="reuse-chip">
              {{ fmtNum(r.reusePct, 0) }}%
            </v-chip>
          </div>
          <v-chip
            size="x-small"
            variant="tonal"
            :color="r.statusKind === 'err' ? 'error' : r.statusKind === 'warn' ? 'warning' : 'success'"
          >
            {{ r.statusText }}
          </v-chip>
        </div>

        <div class="d-flex align-center flex-wrap ga-3 m3-label-md text-medium-emphasis">
          <span v-if="r.decodeTokS != null">
            Decode <strong class="text-primary">{{ fmtNum(r.decodeTokS, 1) }}</strong> t/s
          </span>
          <span v-if="r.prefillTokS != null">
            Prefill {{ fmtNum(r.prefillTokS, 0) }} t/s
          </span>
          <span v-if="r.outputTokens != null">
            {{ t('table.colOut') }} {{ fmtTokens(r.outputTokens) }}
          </span>
          <span v-if="r.draftPct != null">
            {{ t('table.colDraft') }} {{ fmtNum(r.draftPct, 0) }}%
          </span>
          <span v-if="r.hitPct != null">
            {{ t('table.colHit') }} {{ fmtNum(r.hitPct, 1) }}%
          </span>
          <span v-if="r.durationS != null" class="ml-auto">
            {{ fmtNum(r.durationS, 1) }}s
          </span>
        </div>
      </div>
    </div>

    <!-- Clean Material You Pagination Footer -->
    <div v-if="totalPages > 1" class="pager-bar d-flex align-center justify-space-between pt-3 mt-auto">
      <span class="m3-label-md text-medium-emphasis tabular">
        {{ t('table.pageInfo', { page, total: totalPages, count: recentRows.length }) }}
      </span>
      <div class="d-flex align-center ga-2">
        <v-btn
          icon
          size="small"
          width="36"
          height="36"
          variant="tonal"
          :disabled="page <= 1"
          :aria-label="t('table.prevPage')"
          @click="page = Math.max(1, page - 1)"
        >
          <v-icon :icon="mdiChevronLeft" size="20" />
        </v-btn>
        <v-btn
          icon
          size="small"
          width="36"
          height="36"
          variant="tonal"
          :disabled="page >= totalPages"
          :aria-label="t('table.nextPage')"
          @click="page = Math.min(totalPages, page + 1)"
        >
          <v-icon :icon="mdiChevronRight" size="20" />
        </v-btn>
      </div>
    </div>
  </v-card>
</template>

<script setup>
import { ref, computed, watch } from 'vue'
import { mdiChevronLeft, mdiChevronRight } from '@mdi/js'
import { fmtNum, fmtTokens, formatClock } from '../utils/format.js'
import { useI18n } from '../composables/useI18n.js'

const { t } = useI18n()

const PAGE_SIZE = 6

const props = defineProps({
  requests: { type: Array, required: true },
  lastUpdated: { type: Date, default: null },
  paused: { type: Boolean, default: false },
})

const page = ref(1)
const recentRows = computed(() => props.requests.slice(0, 20))
const totalPages = computed(() => Math.max(1, Math.ceil(recentRows.value.length / PAGE_SIZE)))

watch(totalPages, (tp) => {
  if (page.value > tp) page.value = tp
})

const pagedRows = computed(() => {
  const start = (page.value - 1) * PAGE_SIZE
  return recentRows.value.slice(start, start + PAGE_SIZE)
})

const flags = computed(() => ({
  hasDraft: recentRows.value.some((r) => r.draftPct != null),
  hasHit: recentRows.value.some((r) => r.hitPct != null),
}))

const colSpan = computed(() => 7 + (flags.value.hasDraft ? 1 : 0) + (flags.value.hasHit ? 1 : 0))
</script>

<style scoped>
.table-frame {
  border-radius: 18px;
  background: var(--m3-surface-low);
  overflow: hidden;
}

.m3-table {
  background: transparent !important;
}

.m3-table :deep(.v-table__wrapper) {
  background: transparent !important;
  overflow-y: visible;
  scrollbar-width: none;
}

.m3-table :deep(.v-table__wrapper::-webkit-scrollbar) {
  display: none;
}

.m3-table :deep(th) {
  background: var(--m3-surface-high) !important;
  font-size: 12px !important;
  font-weight: 600 !important;
  color: var(--m3-on-surface-variant) !important;
  border-bottom: 1px solid color-mix(in srgb, var(--m3-outline-variant) 45%, transparent) !important;
  white-space: nowrap;
  height: 40px !important;
  padding: 0 12px !important;
}

.m3-table :deep(td) {
  font-size: 13px !important;
  white-space: nowrap;
  height: 45px !important;
  padding: 0 12px !important;
  border-bottom: 1px solid color-mix(in srgb, var(--m3-outline-variant) 22%, transparent) !important;
}

.m3-table :deep(tbody tr:last-child td) {
  border-bottom: 0 !important;
}

.m3-table :deep(tbody tr) {
  transition: background-color 140ms ease;
}

.m3-table :deep(tbody tr:hover) {
  background: color-mix(in srgb, var(--m3-primary) 8%, transparent) !important;
}

.reuse-chip {
  background: var(--m3-surface-highest) !important;
  color: var(--m3-on-surface-variant) !important;
}

/* Mobile stacked card view for Android phones */
.mobile-list {
  display: none;
  flex-direction: column;
  gap: 8px;
}

.mobile-req-item {
  padding: 12px 14px;
  border-radius: 16px;
  background: var(--m3-surface-low);
}

.mobile-empty {
  padding: 36px 16px;
  text-align: center;
  border-radius: 16px;
  background: var(--m3-surface-low);
  font-size: 13px;
}

@media (max-width: 679px) {
  .req-card {
    padding: 16px !important;
  }
  .desktop-table {
    display: none;
  }
  .mobile-list {
    display: flex;
  }
}
</style>
