<template>
  <v-row dense class="bento-row">
    <!-- Row 1 Left (7/12 on lg+): Inference Speed Trend -->
    <v-col cols="12" lg="7">
      <v-card class="m3-card-xl pa-5 h-100 d-flex flex-column">
        <div class="d-flex align-start justify-space-between flex-wrap ga-2 mb-3">
          <div>
            <h2 class="m3-title-lg">{{ t('charts.speedTitle') }}</h2>
            <p class="m3-body-sm text-medium-emphasis mb-0 mt-0.5">
              {{ t('charts.speedSub') }}
            </p>
          </div>
          <div v-if="speedChartData.avgDecode != null" class="d-flex flex-wrap ga-2 tabular">
            <v-chip size="x-small" variant="tonal" color="primary">
              {{ t('charts.decodeAvgChip', { n: fmtNum(speedChartData.avgDecode, 1) }) }}
            </v-chip>
            <v-chip v-if="speedChartData.avgPrefill != null" size="x-small" variant="tonal" color="tertiary">
              {{ t('charts.prefillAvgChip', { n: fmtNum(speedChartData.avgPrefill, 0) }) }}
            </v-chip>
          </div>
        </div>

        <div class="chart-wrap flex-grow-1">
          <VChart
            v-if="speedChartData.hasData"
            :option="speedChartOption"
            autoresize
          />
          <div v-else class="chart-empty">
            {{ t('charts.speedEmpty') }}
          </div>
        </div>
      </v-card>
    </v-col>

    <!-- Row 1 Right (5/12 on lg+): Real-time VRAM & RAM -->
    <v-col cols="12" lg="5">
      <v-card class="m3-card-xl pa-5 h-100 d-flex flex-column">
        <div class="d-flex align-start justify-space-between flex-wrap ga-2 mb-3">
          <div>
            <h2 class="m3-title-lg">{{ t('charts.resourceTitle') }}</h2>
            <p class="m3-body-sm text-medium-emphasis mb-0 mt-0.5 tabular">
              {{ t('charts.resourceSub', { n: Math.min(FIXED_SLOTS, resourceRing.length) }) }}
            </p>
          </div>
          <M3SegmentedButton
            v-model="resourceUnit"
            size="sm"
            :options="[
              { value: 'gib', label: 'GiB' },
              { value: 'pct', label: '%' },
            ]"
            :aria-label="t('charts.resourceUnit')"
          />
        </div>

        <div class="chart-wrap chart-wrap-rolling flex-grow-1">
          <template v-if="resourceRing.length > 0">
            <VChart
              class="rolling-chart-canvas"
              :option="resourceChartOption"
              autoresize
            />
            <div class="rolling-xaxis tabular" style="margin-left: 44px; margin-right: 16px;" aria-hidden="true">
              <span
                v-for="tick in rollingTimeTicks"
                :key="tick.seq"
                class="rolling-xaxis-tick"
                :style="{ left: `${tick.pct}%` }"
              >
                {{ tick.label }}
              </span>
            </div>
          </template>
          <div v-else class="chart-empty">{{ t('charts.resourceEmpty') }}</div>
        </div>
      </v-card>
    </v-col>

    <!-- Row 2 Left (6/12 on lg+): CPU / GPU Utilization -->
    <v-col v-if="hasComputeData" cols="12" lg="6">
      <v-card class="m3-card-xl pa-5 h-100 d-flex flex-column">
        <div class="d-flex align-start justify-space-between flex-wrap ga-2 mb-3">
          <div>
            <h2 class="m3-title-lg">{{ t('charts.computeTitle') }}</h2>
            <p class="m3-body-sm text-medium-emphasis mb-0 mt-0.5 tabular">
              {{ t('charts.computeSub', { n: Math.min(FIXED_SLOTS, resourceRing.length) }) }}
            </p>
          </div>
          <div class="d-flex flex-wrap ga-2 tabular">
            <v-chip v-if="latestTelemetry.gpuUtil != null" size="x-small" variant="tonal" color="primary">
              GPU {{ fmtNum(latestTelemetry.gpuUtil, 0) }}%
            </v-chip>
            <v-chip v-if="latestTelemetry.cpuUtil != null" size="x-small" variant="tonal" color="success">
              CPU {{ fmtNum(latestTelemetry.cpuUtil, 0) }}%
            </v-chip>
          </div>
        </div>

        <div class="chart-wrap chart-wrap-rolling flex-grow-1">
          <VChart
            class="rolling-chart-canvas"
            :option="computeChartOption"
            autoresize
          />
          <div class="rolling-xaxis tabular" style="margin-left: 44px; margin-right: 16px;" aria-hidden="true">
            <span
              v-for="tick in rollingTimeTicks"
              :key="tick.seq"
              class="rolling-xaxis-tick"
              :style="{ left: `${tick.pct}%` }"
            >
              {{ tick.label }}
            </span>
          </div>
        </div>
      </v-card>
    </v-col>

    <!-- Row 2 Right (6/12 on lg+): GPU Temp & Power -->
    <v-col v-if="hasThermalData" cols="12" :lg="hasComputeData ? 6 : 12">
      <v-card class="m3-card-xl pa-5 h-100 d-flex flex-column">
        <div class="d-flex align-start justify-space-between flex-wrap ga-2 mb-3">
          <div>
            <h2 class="m3-title-lg">{{ t('charts.thermalTitle') }}</h2>
            <p class="m3-body-sm text-medium-emphasis mb-0 mt-0.5">
              {{ t('charts.thermalSub') }}
            </p>
          </div>
          <div class="d-flex flex-wrap ga-2 tabular">
            <v-chip v-if="latestTelemetry.gpuTemp != null" size="x-small" variant="tonal" color="warning">
              {{ fmtNum(latestTelemetry.gpuTemp, 0) }} °C
            </v-chip>
            <v-chip v-if="latestTelemetry.gpuPower != null" size="x-small" variant="tonal" color="tertiary">
              {{ fmtNum(latestTelemetry.gpuPower, 0) }} W
            </v-chip>
          </div>
        </div>

        <div class="chart-wrap chart-wrap-rolling flex-grow-1">
          <VChart
            class="rolling-chart-canvas"
            :option="thermalChartOption"
            autoresize
          />
          <div class="rolling-xaxis tabular" style="margin-left: 46px; margin-right: 48px;" aria-hidden="true">
            <span
              v-for="tick in rollingTimeTicks"
              :key="tick.seq"
              class="rolling-xaxis-tick"
              :style="{ left: `${tick.pct}%` }"
            >
              {{ tick.label }}
            </span>
          </div>
        </div>
      </v-card>
    </v-col>

    <!-- Row 3 Left (5/12 on lg+): Cache & Draft Efficiency -->
    <v-col cols="12" lg="5">
      <v-card class="m3-card-xl pa-5 h-100 d-flex flex-column">
        <div class="d-flex align-start justify-space-between flex-wrap ga-2 mb-3">
          <div>
            <h2 class="m3-title-lg">{{ t('charts.efficiencyTitle') }}</h2>
            <p class="m3-body-sm text-medium-emphasis mb-0 mt-0.5">
              {{ t('charts.efficiencySub') }}
            </p>
          </div>
        </div>

        <div class="chart-wrap chart-wrap-tall flex-grow-1">
          <VChart
            v-if="efficiencyChartData.hasData"
            :option="efficiencyChartOption"
            autoresize
          />
          <div v-else class="chart-empty">{{ t('charts.efficiencyEmpty') }}</div>
        </div>
      </v-card>
    </v-col>

    <!-- Row 2 Right (7/12 on lg+): Slot for Recent Requests Table -->
    <v-col cols="12" lg="7">
      <slot name="requests-table" />
    </v-col>
  </v-row>
</template>

<script setup>
import { ref, computed, shallowRef, watch } from 'vue'
import * as echarts from 'echarts/core'
import VChart from 'vue-echarts'
import M3SegmentedButton from './M3SegmentedButton.vue'
import { fmtNum, formatUnixTime, hexAlpha } from '../utils/format.js'
import { useI18n } from '../composables/useI18n.js'

const { t, resolvedLocale } = useI18n()

const props = defineProps({
  requests: { type: Array, required: true },
  resourceRing: { type: Array, required: true },
  palette: { type: Object, required: true },
})

function readSavedResourceUnit() {
  try {
    const v = localStorage.getItem('strata.m3.resourceUnit')
    return v === 'pct' ? 'pct' : 'gib'
  } catch (_) {
    return 'gib'
  }
}

const resourceUnit = ref(readSavedResourceUnit())
watch(resourceUnit, (val) => {
  try {
    localStorage.setItem('strata.m3.resourceUnit', val)
  } catch (_) {}
})

const baseTooltip = computed(() => ({
  trigger: 'axis',
  confine: true,
  backgroundColor: props.palette.surfaceHigh,
  borderColor: props.palette.outlineVariant,
  borderWidth: 1,
  padding: [10, 14],
  textStyle: {
    color: props.palette.onSurface,
    fontSize: 13,
  },
  extraCssText: 'border-radius: 14px; box-shadow: 0 8px 24px rgba(0,0,0,0.28);',
}))

// Chart 1: Speed Trend (fingerprint-memoized so polling doesn't trigger redraws when requests are unchanged)
const speedChartData = computed(() => {
  const chronological = props.requests
    .slice(0, 50)
    .reverse()
    .filter((r) => r.decodeTokS != null || r.prefillTokS != null)

  const labels = chronological.map((r) => r.timeStr)
  const decode = chronological.map((r) => (r.decodeTokS != null ? Number(r.decodeTokS.toFixed(1)) : null))
  const prefill = chronological.map((r) => (r.prefillTokS != null ? Number(r.prefillTokS.toFixed(0)) : null))

  const validDecode = decode.filter((v) => v != null)
  const validPrefill = prefill.filter((v) => v != null)
  const avgDecode = validDecode.length ? validDecode.reduce((a, b) => a + b, 0) / validDecode.length : null
  const avgPrefill = validPrefill.length ? validPrefill.reduce((a, b) => a + b, 0) / validPrefill.length : null

  return { hasData: chronological.length > 0, labels, decode, prefill, avgDecode, avgPrefill }
})

function buildSpeedOption() {
  const p = props.palette
  const d = speedChartData.value
  return {
    animationDuration: 320,
    animationDurationUpdate: 380,
    animationEasingUpdate: 'cubicOut',
    grid: { top: 48, right: 56, bottom: 26, left: 46 },
    tooltip: {
      ...baseTooltip.value,
      axisPointer: { type: 'line', lineStyle: { color: p.outlineVariant, type: 'dashed' } },
    },
    legend: {
      top: 0,
      left: 'center',
      icon: 'circle',
      itemWidth: 8,
      itemHeight: 8,
      itemGap: 18,
      textStyle: { color: p.onSurfaceVariant, fontSize: 12 },
    },
    xAxis: {
      type: 'category',
      boundaryGap: false,
      data: d.labels,
      axisLine: { lineStyle: { color: p.outlineVariant } },
      axisLabel: { color: p.onSurfaceVariant, fontSize: 11 },
      axisTick: { show: false },
    },
    yAxis: [
      {
        type: 'value',
        name: 'Decode',
        nameTextStyle: { color: p.onSurfaceVariant, fontSize: 11, padding: [0, 0, 0, -10] },
        splitLine: { lineStyle: { color: hexAlpha(p.outlineVariant, 0.35), type: 'dashed' } },
        axisLabel: { color: p.onSurfaceVariant, fontSize: 11 },
      },
      {
        type: 'value',
        name: 'Prefill',
        nameTextStyle: { color: p.onSurfaceVariant, fontSize: 11, padding: [0, -10, 0, 0] },
        splitLine: { show: false },
        axisLabel: { color: p.onSurfaceVariant, fontSize: 11 },
      },
    ],
    series: [
      {
        id: 'decode',
        name: 'Decode (tok/s)',
        type: 'line',
        yAxisIndex: 0,
        smooth: 0.3,
        smoothMonotone: 'x',
        clip: true,
        showSymbol: d.decode.length <= 16,
        symbolSize: 6,
        connectNulls: true,
        data: d.decode,
        itemStyle: { color: p.primary },
        lineStyle: { width: 2.5, color: p.primary },
        areaStyle: {
          color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
            { offset: 0, color: hexAlpha(p.primary, 0.32) },
            { offset: 1, color: hexAlpha(p.primary, 0.01) },
          ]),
        },
      },
      {
        id: 'prefill',
        name: 'Prefill (tok/s)',
        type: 'line',
        yAxisIndex: 1,
        smooth: 0.3,
        smoothMonotone: 'x',
        clip: true,
        showSymbol: d.prefill.length <= 16,
        symbolSize: 5,
        connectNulls: true,
        data: d.prefill,
        itemStyle: { color: p.tertiary },
        lineStyle: { width: 2, color: p.tertiary },
        areaStyle: {
          color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
            { offset: 0, color: hexAlpha(p.tertiary, 0.2) },
            { offset: 1, color: hexAlpha(p.tertiary, 0.01) },
          ]),
        },
      },
    ],
  }
}

const speedChartOption = shallowRef(buildSpeedOption())
let lastSpeedSig = ''
watch(
  [speedChartData, () => props.palette, resolvedLocale],
  () => {
    const d = speedChartData.value
    const p = props.palette
    const sig = JSON.stringify([d.labels, d.decode, d.prefill, p.primary, p.tertiary, p.onSurface, resolvedLocale.value])
    if (sig === lastSpeedSig) return
    lastSpeedSig = sig
    speedChartOption.value = buildSpeedOption()
  },
  { immediate: true }
)

const FIXED_SLOTS = 60
const TICK_STEP = 12

// Shared rolling window metadata computed once per poll for all 3 real-time charts
const rollingMeta = computed(() => {
  const ring = props.resourceRing
  const slice = ring.slice(-(FIXED_SLOTS + 1))
  const tickSlice = ring.slice(-(FIXED_SLOTS + TICK_STEP + 2))
  const timeBySeq = new Map()
  for (const pt of tickSlice) {
    const seq = typeof pt.seq === 'number' ? pt.seq : 0
    timeBySeq.set(seq, formatUnixTime(pt.t))
  }
  const firstSeq = slice.length > 0 ? (slice[0].seq ?? 0) : 0
  const lastSeq = slice.length > 0 ? (slice[slice.length - 1].seq ?? 0) : 0
  const xMin = lastSeq - firstSeq >= FIXED_SLOTS - 1 ? lastSeq - (FIXED_SLOTS - 1) : firstSeq
  const xMax = xMin + (FIXED_SLOTS - 1)
  return { slice, tickSlice, xMin, xMax, timeBySeq }
})

// Smoothly-sliding HTML X-axis ticks synced to `xMin..xMax` (340ms cubic-out, matching ECharts waveform)
const rollingTimeTicks = computed(() => {
  const { tickSlice, xMin } = rollingMeta.value
  const span = FIXED_SLOTS - 1
  const ticks = []
  for (const pt of tickSlice) {
    const seq = typeof pt.seq === 'number' ? pt.seq : 0
    if (seq % TICK_STEP !== 0) continue
    const pct = ((seq - xMin) / span) * 100
    if (pct < -18 || pct > 118) continue
    ticks.push({ seq, label: formatUnixTime(pt.t), pct })
  }
  return ticks
})

function buildScrollingPoints(slice, extractor) {
  const points = []
  for (const pt of slice) {
    const seq = typeof pt.seq === 'number' ? pt.seq : 0
    // Stable `id` ensures ECharts DataDiffer matches each sample by identity (pure horizontal slide, zero vertical wobble)
    points.push({ id: String(seq), value: [seq, extractor(pt)] })
  }
  return points
}

function makeScrollingXAxis(meta, p) {
  return {
    type: 'value',
    min: meta.xMin,
    max: meta.xMax,
    splitNumber: 5,
    splitLine: { show: false },
    axisLine: { lineStyle: { color: p.outlineVariant } },
    axisTick: { show: false },
    axisLabel: { show: false },
  }
}

function makeScrollingTooltip(win, base, extra = {}) {
  return {
    ...base,
    ...extra,
    formatter: (params) => {
      if (!Array.isArray(params) || !params.length) return ''
      const seq = Math.round(params[0].axisValue)
      const time = win.timeBySeq.get(seq) || ''
      const rows = params
        .map((item) => {
          const val = Array.isArray(item.value) ? item.value[1] : item.value
          if (val == null) return ''
          const formatted = extra.valueFormatter ? extra.valueFormatter(val) : val
          return `<div style="display:flex;align-items:center;justify-content:space-between;gap:14px;margin-top:3px"><span>${item.marker}${item.seriesName}</span><strong>${formatted}</strong></div>`
        })
        .filter(Boolean)
        .join('')
      return rows ? `<div style="font-size:11px;opacity:.75;margin-bottom:2px">${time}</div>${rows}` : ''
    },
  }
}

// Chart 2: Real-time VRAM & RAM (smoothly scrolling 60-slot clipped window)
const resourceChartOption = computed(() => {
  const p = props.palette
  const isPct = resourceUnit.value === 'pct'
  const meta = rollingMeta.value
  const vramPoints = buildScrollingPoints(meta.slice, (pt) => (isPct ? pt.vramPct : pt.vramGib))
  const ramPoints = buildScrollingPoints(meta.slice, (pt) => (isPct ? pt.ramPct : pt.ramGib))

  const series = []
  if (vramPoints.some((pt) => pt.value[1] != null)) {
    series.push({
      id: 'vram',
      name: isPct ? 'VRAM (%)' : 'VRAM (GiB)',
      type: 'line',
      smooth: 0.25,
      smoothMonotone: 'x',
      clip: true,
      showSymbol: false,
      connectNulls: false,
      data: vramPoints,
      itemStyle: { color: p.primary },
      lineStyle: { width: 2.5, color: p.primary },
      areaStyle: {
        color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
          { offset: 0, color: hexAlpha(p.primary, 0.28) },
          { offset: 1, color: hexAlpha(p.primary, 0.01) },
        ]),
      },
    })
  }
  if (ramPoints.some((pt) => pt.value[1] != null)) {
    series.push({
      id: 'ram',
      name: isPct ? 'RAM (%)' : 'RAM (GiB)',
      type: 'line',
      smooth: 0.25,
      smoothMonotone: 'x',
      clip: true,
      showSymbol: false,
      connectNulls: false,
      data: ramPoints,
      itemStyle: { color: p.success },
      lineStyle: { width: 2.2, color: p.success },
      areaStyle: {
        color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
          { offset: 0, color: hexAlpha(p.success, 0.22) },
          { offset: 1, color: hexAlpha(p.success, 0.01) },
        ]),
      },
    })
  }

  return {
    animation: true,
    animationDuration: 300,
    animationDurationUpdate: 340,
    animationEasingUpdate: 'cubicOut',
    grid: { top: 40, right: 16, bottom: 8, left: 44 },
    tooltip: makeScrollingTooltip(meta, baseTooltip.value, {
      valueFormatter: (v) => (isPct ? `${v}%` : `${v} GiB`),
    }),
    legend: {
      top: 0,
      left: 'center',
      icon: 'circle',
      itemWidth: 8,
      itemHeight: 8,
      itemGap: 16,
      textStyle: { color: p.onSurfaceVariant, fontSize: 12 },
    },
    xAxis: makeScrollingXAxis(meta, p),
    yAxis: {
      type: 'value',
      min: 0,
      max: isPct ? 100 : undefined,
      splitLine: { lineStyle: { color: hexAlpha(p.outlineVariant, 0.35), type: 'dashed' } },
      axisLabel: {
        color: p.onSurfaceVariant,
        fontSize: 11,
        formatter: isPct ? '{value}%' : '{value}G',
      },
    },
    series,
  }
})

// Chart 3 & 4: System Telemetry (CPU/GPU Util + GPU Temp/Power — smooth 60-slot clipped scroll)
const latestTelemetry = computed(() => {
  const ring = props.resourceRing
  return ring.length > 0 ? ring[ring.length - 1] : {}
})

const hasComputeData = computed(() =>
  props.resourceRing.some((pt) => pt.gpuUtil != null || pt.cpuUtil != null)
)

const hasThermalData = computed(() =>
  props.resourceRing.some((pt) => pt.gpuTemp != null || pt.gpuPower != null)
)

const computeChartOption = computed(() => {
  void resolvedLocale.value
  const p = props.palette
  const meta = rollingMeta.value
  const gpuPoints = buildScrollingPoints(meta.slice, (pt) => pt.gpuUtil)
  const cpuPoints = buildScrollingPoints(meta.slice, (pt) => pt.cpuUtil)

  const series = []
  if (gpuPoints.some((pt) => pt.value[1] != null)) {
    series.push({
      id: 'gpu-util',
      name: t('charts.legendGpuUtil'),
      type: 'line',
      smooth: 0.25,
      smoothMonotone: 'x',
      clip: true,
      showSymbol: false,
      connectNulls: false,
      data: gpuPoints,
      itemStyle: { color: p.primary },
      lineStyle: { width: 2.4, color: p.primary },
      areaStyle: {
        color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
          { offset: 0, color: hexAlpha(p.primary, 0.28) },
          { offset: 1, color: hexAlpha(p.primary, 0.01) },
        ]),
      },
    })
  }
  if (cpuPoints.some((pt) => pt.value[1] != null)) {
    series.push({
      id: 'cpu-util',
      name: t('charts.legendCpuUtil'),
      type: 'line',
      smooth: 0.25,
      smoothMonotone: 'x',
      clip: true,
      showSymbol: false,
      connectNulls: false,
      data: cpuPoints,
      itemStyle: { color: p.success },
      lineStyle: { width: 2.2, color: p.success },
      areaStyle: {
        color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
          { offset: 0, color: hexAlpha(p.success, 0.22) },
          { offset: 1, color: hexAlpha(p.success, 0.01) },
        ]),
      },
    })
  }

  return {
    animation: true,
    animationDuration: 300,
    animationDurationUpdate: 340,
    animationEasingUpdate: 'cubicOut',
    grid: { top: 40, right: 16, bottom: 8, left: 44 },
    tooltip: makeScrollingTooltip(meta, baseTooltip.value, {
      valueFormatter: (v) => `${v}%`,
    }),
    legend: {
      top: 0,
      left: 'center',
      icon: 'circle',
      itemWidth: 8,
      itemHeight: 8,
      itemGap: 16,
      textStyle: { color: p.onSurfaceVariant, fontSize: 12 },
    },
    xAxis: makeScrollingXAxis(meta, p),
    yAxis: {
      type: 'value',
      min: 0,
      max: 100,
      splitLine: { lineStyle: { color: hexAlpha(p.outlineVariant, 0.35), type: 'dashed' } },
      axisLabel: { color: p.onSurfaceVariant, fontSize: 11, formatter: '{value}%' },
    },
    series,
  }
})

const thermalChartOption = computed(() => {
  void resolvedLocale.value
  const p = props.palette
  const meta = rollingMeta.value
  const tempPoints = buildScrollingPoints(meta.slice, (pt) => pt.gpuTemp)
  const powerPoints = buildScrollingPoints(meta.slice, (pt) => pt.gpuPower)

  const series = []
  if (tempPoints.some((pt) => pt.value[1] != null)) {
    series.push({
      id: 'gpu-temp',
      name: t('charts.legendGpuTemp'),
      type: 'line',
      yAxisIndex: 0,
      smooth: 0.25,
      smoothMonotone: 'x',
      clip: true,
      showSymbol: false,
      connectNulls: false,
      data: tempPoints,
      itemStyle: { color: p.warning },
      lineStyle: { width: 2.4, color: p.warning },
      areaStyle: {
        color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
          { offset: 0, color: hexAlpha(p.warning, 0.26) },
          { offset: 1, color: hexAlpha(p.warning, 0.01) },
        ]),
      },
    })
  }
  if (powerPoints.some((pt) => pt.value[1] != null)) {
    series.push({
      id: 'gpu-power',
      name: t('charts.legendGpuPower'),
      type: 'line',
      yAxisIndex: 1,
      smooth: 0.25,
      smoothMonotone: 'x',
      clip: true,
      showSymbol: false,
      connectNulls: false,
      data: powerPoints,
      itemStyle: { color: p.tertiary },
      lineStyle: { width: 2.2, color: p.tertiary },
      areaStyle: {
        color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
          { offset: 0, color: hexAlpha(p.tertiary, 0.22) },
          { offset: 1, color: hexAlpha(p.tertiary, 0.01) },
        ]),
      },
    })
  }

  return {
    animation: true,
    animationDuration: 300,
    animationDurationUpdate: 340,
    animationEasingUpdate: 'cubicOut',
    grid: { top: 44, right: 48, bottom: 8, left: 46 },
    tooltip: makeScrollingTooltip(meta, baseTooltip.value),
    legend: {
      top: 0,
      left: 'center',
      icon: 'circle',
      itemWidth: 8,
      itemHeight: 8,
      itemGap: 16,
      textStyle: { color: p.onSurfaceVariant, fontSize: 12 },
    },
    xAxis: makeScrollingXAxis(meta, p),
    yAxis: [
      {
        type: 'value',
        name: '°C',
        min: 0,
        max: 100,
        nameTextStyle: { color: p.onSurfaceVariant, fontSize: 11, padding: [0, 0, 0, -10] },
        splitLine: { lineStyle: { color: hexAlpha(p.outlineVariant, 0.35), type: 'dashed' } },
        axisLabel: { color: p.onSurfaceVariant, fontSize: 11, formatter: '{value}°' },
      },
      {
        type: 'value',
        name: 'W',
        min: 0,
        nameTextStyle: { color: p.onSurfaceVariant, fontSize: 11, padding: [0, -10, 0, 0] },
        splitLine: { show: false },
        axisLabel: { color: p.onSurfaceVariant, fontSize: 11, formatter: '{value}W' },
      },
    ],
    series,
  }
})

// Chart 5: Cache & Draft Efficiency (fingerprint-memoized so polling doesn't trigger redraws when requests are unchanged)
const efficiencyChartData = computed(() => {
  const chronological = props.requests.slice(0, 40).reverse()
  const labels = chronological.map((r) => r.timeStr)
  const hit = chronological.map((r) => (r.hitPct != null ? Number(r.hitPct.toFixed(1)) : null))
  const reuse = chronological.map((r) => (r.reusePct != null ? Number(r.reusePct.toFixed(1)) : null))
  const draft = chronological.map((r) => (r.draftPct != null ? Number(r.draftPct.toFixed(1)) : null))

  const hasHit = hit.some((v) => v != null)
  const hasReuse = reuse.some((v) => v != null)
  const hasDraft = draft.some((v) => v != null)

  return { hasData: hasHit || hasReuse || hasDraft, labels, hit, reuse, draft, hasHit, hasReuse, hasDraft }
})

function buildEfficiencyOption() {
  const p = props.palette
  const d = efficiencyChartData.value
  const series = []

  if (d.hasHit) {
    series.push({
      id: 'expert-hit',
      name: t('charts.legendExpertHit'),
      type: 'line',
      smooth: 0.3,
      clip: true,
      showSymbol: d.labels.length <= 16,
      symbolSize: 5,
      connectNulls: true,
      data: d.hit,
      itemStyle: { color: p.primary },
      lineStyle: { width: 2.3, color: p.primary },
    })
  }
  if (d.hasReuse) {
    series.push({
      id: 'kv-reuse',
      name: t('charts.legendKvReuse'),
      type: 'line',
      smooth: 0.3,
      clip: true,
      showSymbol: d.labels.length <= 16,
      symbolSize: 5,
      connectNulls: true,
      data: d.reuse,
      itemStyle: { color: p.success },
      lineStyle: { width: 2.2, color: p.success },
    })
  }
  if (d.hasDraft) {
    series.push({
      id: 'draft-accept',
      name: t('charts.legendDraft'),
      type: 'line',
      smooth: 0.3,
      clip: true,
      showSymbol: d.labels.length <= 16,
      symbolSize: 5,
      connectNulls: true,
      data: d.draft,
      itemStyle: { color: p.tertiary },
      lineStyle: { width: 2.2, color: p.tertiary },
    })
  }

  return {
    animationDuration: 300,
    animationDurationUpdate: 320,
    animationEasingUpdate: 'cubicOut',
    grid: { top: 40, right: 16, bottom: 26, left: 44 },
    tooltip: {
      ...baseTooltip.value,
      valueFormatter: (val) => (val == null ? '—' : `${val}%`),
    },
    legend: {
      top: 0,
      left: 'center',
      icon: 'circle',
      itemWidth: 8,
      itemHeight: 8,
      itemGap: 14,
      textStyle: { color: p.onSurfaceVariant, fontSize: 12 },
    },
    xAxis: {
      type: 'category',
      boundaryGap: false,
      data: d.labels,
      axisLine: { lineStyle: { color: p.outlineVariant } },
      axisLabel: { color: p.onSurfaceVariant, fontSize: 11 },
      axisTick: { show: false },
    },
    yAxis: {
      type: 'value',
      min: 0,
      max: 100,
      splitLine: { lineStyle: { color: hexAlpha(p.outlineVariant, 0.35), type: 'dashed' } },
      axisLabel: { color: p.onSurfaceVariant, fontSize: 11, formatter: '{value}%' },
    },
    series,
  }
}

const efficiencyChartOption = shallowRef(buildEfficiencyOption())
let lastEffSig = ''
watch(
  [efficiencyChartData, () => props.palette, resolvedLocale],
  () => {
    const d = efficiencyChartData.value
    const p = props.palette
    const sig = JSON.stringify([d.labels, d.hit, d.reuse, d.draft, p.primary, p.success, p.tertiary, p.onSurface, resolvedLocale.value])
    if (sig === lastEffSig) return
    lastEffSig = sig
    efficiencyChartOption.value = buildEfficiencyOption()
  },
  { immediate: true }
)
</script>

<style scoped>
.chart-wrap {
  width: 100%;
  height: 290px;
  overflow: hidden;
  border-radius: 12px;
}

.chart-wrap-rolling {
  display: flex;
  flex-direction: column;
}

.rolling-chart-canvas {
  flex: 1 1 auto;
  min-height: 0;
}

.rolling-xaxis {
  position: relative;
  height: 20px;
  flex-shrink: 0;
  overflow: hidden;
  pointer-events: none;
  -webkit-mask-image: linear-gradient(to right, transparent 0%, #000 5%, #000 95%, transparent 100%);
  mask-image: linear-gradient(to right, transparent 0%, #000 5%, #000 95%, transparent 100%);
}

.rolling-xaxis-tick {
  position: absolute;
  top: 2px;
  transform: translateX(-50%);
  white-space: nowrap;
  font-size: 11px;
  line-height: 16px;
  color: var(--m3-on-surface-variant);
  transition: left 340ms cubic-bezier(0.22, 1, 0.36, 1),
    color 300ms cubic-bezier(0.2, 0, 0, 1);
  will-change: left;
}

.chart-wrap-tall {
  height: 330px;
}

@media (max-width: 599px) {
  .chart-wrap,
  .chart-wrap-tall {
    height: 225px;
  }
}

.chart-empty {
  height: 100%;
  display: grid;
  place-items: center;
  text-align: center;
  font-size: 13px;
  color: var(--m3-on-surface-variant);
  background: var(--m3-surface-low);
  border-radius: 20px;
  padding: 20px;
}

.unit-toggle {
  background: var(--m3-surface-high);
  height: 28px;
}
</style>
