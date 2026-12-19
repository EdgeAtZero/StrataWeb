<template>
  <v-card class="m3-card-xl px-5 py-3">
    <div class="d-flex align-center justify-space-between flex-wrap ga-3">
      <!-- Left: Brand + Model Identity -->
      <div class="d-flex align-center ga-3" style="min-width: 0">
        <div class="brand-avatar">
          <svg viewBox="0 0 24 24" width="21" height="21" fill="none">
            <rect x="3" y="4" width="18" height="4.2" rx="2.1" fill="currentColor" opacity="0.96" />
            <rect x="3" y="9.9" width="13.5" height="4.2" rx="2.1" fill="currentColor" opacity="0.72" />
            <rect x="3" y="15.8" width="9" height="4.2" rx="2.1" fill="currentColor" opacity="0.46" />
          </svg>
        </div>

        <div class="d-flex flex-column model-meta-stack">
          <!-- Line 1: Model Name -->
          <div class="d-flex align-center model-title-row">
            <h1 class="m3-headline-sm text-truncate model-title" :title="modelName">
              {{ modelName }}
            </h1>
          </div>

          <!-- Line 2: Clean inline metadata (context · version · GPU · uptime) -->
          <div v-if="metaItems.length" class="model-sub-row m3-body-sm text-medium-emphasis tabular">
            <template v-for="(item, idx) in metaItems" :key="idx">
              <span v-if="idx > 0" class="meta-sep" aria-hidden="true">·</span>
              <span :class="item.cls">{{ item.text }}</span>
            </template>
          </div>
        </div>
      </div>

      <!-- Right: Standalone Load/Unload Model Button + Settings Button -->
      <div class="d-flex align-center ga-2 topbar-actions">
        <v-chip
          v-if="paused"
          size="small"
          variant="tonal"
          color="warning"
          :prepend-icon="mdiPauseCircleOutline"
          class="cursor-pointer"
          @click="$emit('open-settings')"
        >
          {{ t('app.paused') }}
        </v-chip>

        <!-- Standalone Model Load / Unload Button -->
        <v-tooltip :text="modelBtnTooltip" :disabled="!modelBtnTooltip" location="bottom">
          <template #activator="{ props: tipProps }">
            <span v-bind="tipProps">
              <v-btn
                height="40"
                class="px-5 m3-title-sm"
                :variant="isLoaded ? 'tonal' : 'flat'"
                :color="isLoaded ? 'secondary' : 'primary'"
                :loading="Boolean(modelOp)"
                :disabled="modelBtnDisabled"
                :prepend-icon="isLoaded ? mdiPowerStandby : mdiPlayCircleOutline"
                @click="onModelAction"
              >
                {{ modelBtnLabel }}
              </v-btn>
            </span>
          </template>
        </v-tooltip>

        <!-- Settings Button -->
        <v-tooltip :text="t('settings.btnTip')" location="bottom">
          <template #activator="{ props: tipProps }">
            <v-btn
              v-bind="tipProps"
              icon
              width="40"
              height="40"
              :variant="authRequired ? 'tonal' : 'tonal'"
              :color="authRequired ? 'error' : undefined"
              class="settings-btn"
              :aria-label="t('settings.title')"
              @click="$emit('open-settings')"
            >
              <v-icon :icon="mdiCogOutline" size="21" />
            </v-btn>
          </template>
        </v-tooltip>
      </div>
    </div>

    <!-- Unload Confirmation Dialog -->
    <v-dialog v-model="confirmUnload" max-width="400">
      <v-card class="m3-dialog-card pa-2">
        <v-card-title class="text-subtitle-1 font-weight-semibold px-5 pt-4">
          {{ t('model.confirmUnloadTitle') }}
        </v-card-title>
        <v-card-text class="text-body-2 text-medium-emphasis px-5 py-2">
          {{ t('model.confirmUnloadBody') }}
        </v-card-text>
        <v-card-actions class="px-5 pb-4 pt-2">
          <v-spacer />
          <v-btn variant="text" @click="confirmUnload = false">
            {{ t('model.cancel') }}
          </v-btn>
          <v-btn variant="flat" color="error" @click="doUnload">
            {{ t('model.confirmUnloadBtn') }}
          </v-btn>
        </v-card-actions>
      </v-card>
    </v-dialog>
  </v-card>
</template>

<script setup>
import { ref, computed } from 'vue'
import {
  mdiPlayCircleOutline,
  mdiPowerStandby,
  mdiCogOutline,
  mdiPauseCircleOutline,
} from '@mdi/js'
import { useI18n } from '../composables/useI18n.js'

const { t } = useI18n()

const props = defineProps({
  modelName: { type: String, required: true },
  contextLabel: { type: String, default: '' },
  engineVersion: { type: String, default: '' },
  gpuName: { type: String, default: '' },
  uptimeLabel: { type: String, default: '' },
  runState: { type: Object, required: true },
  connected: { type: Boolean, required: true },
  isLoaded: { type: Boolean, required: true },
  isBusy: { type: Boolean, required: true },
  modelOp: { type: String, default: null },
  paused: { type: Boolean, default: false },
  authRequired: { type: Boolean, default: false },
})

const emit = defineEmits(['load-model', 'unload-model', 'open-settings'])

const confirmUnload = ref(false)

const metaItems = computed(() => {
  const items = []
  if (props.contextLabel) items.push({ text: props.contextLabel, cls: 'meta-strong' })
  if (props.engineVersion) items.push({ text: `v${props.engineVersion}`, cls: 'mono' })
  if (props.gpuName) items.push({ text: props.gpuName, cls: 'meta-gpu' })
  if (props.uptimeLabel) items.push({ text: props.uptimeLabel, cls: '' })
  return items
})

const modelBtnDisabled = computed(() => {
  return !props.connected || props.isBusy || Boolean(props.modelOp)
})

const modelBtnLabel = computed(() => {
  if (props.modelOp === 'load') return t('model.loading')
  if (props.modelOp === 'unload') return t('model.unloading')
  return props.isLoaded ? t('model.unload') : t('model.load')
})

const modelBtnTooltip = computed(() => {
  if (!props.connected) return t('model.offlineTip')
  if (props.isBusy) return t('model.busyTip')
  return ''
})

function onModelAction() {
  if (modelBtnDisabled.value) return
  if (props.isLoaded) {
    confirmUnload.value = true
  } else {
    emit('load-model')
  }
}

function doUnload() {
  confirmUnload.value = false
  emit('unload-model')
}
</script>

<style scoped>
.brand-avatar {
  width: 44px;
  height: 44px;
  border-radius: 14px;
  background: var(--m3-primary-container);
  color: var(--m3-on-primary-container);
  display: grid;
  place-items: center;
  flex-shrink: 0;
}

.model-meta-stack {
  min-width: 0;
  flex: 1;
  gap: 3px;
}

.model-title-row {
  min-width: 0;
  flex-wrap: nowrap;
}

.model-title {
  margin: 0 !important;
  max-width: 420px;
  font-size: 20px;
  line-height: 1.2;
}

.model-sub-row {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 4px 6px;
  line-height: 1.35;
}

.meta-sep {
  opacity: 0.45;
}

.meta-strong {
  color: var(--m3-primary);
  font-weight: 500;
}

.settings-btn {
  background: var(--m3-surface-high) !important;
  border: 1px solid var(--m3-outline-variant) !important;
}

@media (max-width: 599px) {
  .topbar-actions {
    width: 100%;
    justify-content: flex-end;
  }
  .topbar-actions > span {
    flex: 1;
    display: flex;
  }
  .topbar-actions > span :deep(.v-btn) {
    width: 100%;
  }
  .model-title {
    font-size: 18px;
    max-width: 220px;
  }
}
</style>
