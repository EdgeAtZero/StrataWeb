<template>
  <v-dialog
    :model-value="modelValue"
    max-width="560"
    @update:model-value="$emit('update:modelValue', $event)"
  >
    <v-card class="m3-dialog-card settings-dialog">
      <!-- Header -->
      <div class="d-flex align-center justify-space-between px-6 pt-5 pb-3">
        <div class="d-flex align-center ga-3">
          <div class="dialog-icon-badge">
            <v-icon :icon="mdiCogOutline" size="20" />
          </div>
          <h2 class="m3-title-lg">{{ t('settings.title') }}</h2>
        </div>
        <v-btn icon variant="text" size="small" @click="$emit('update:modelValue', false)">
          <v-icon :icon="mdiClose" size="20" />
        </v-btn>
      </div>

      <v-card-text class="px-6 py-2 d-flex flex-column ga-4">
        <!-- 1. Appearance & Language -->
        <section class="setting-group">
          <div class="section-label">{{ t('settings.sectionAppearance') }}</div>

          <div class="setting-row">
            <span class="m3-body-md font-weight-medium">{{ t('settings.language') }}</span>
            <M3SegmentedButton
              :model-value="langSetting"
              size="sm"
              :options="[
                { value: 'auto', label: t('settings.langAuto') },
                { value: 'zh-CN', label: t('settings.langZh') },
                { value: 'en', label: t('settings.langEn') },
              ]"
              :aria-label="t('settings.language')"
              @update:model-value="$emit('update:langSetting', $event)"
            />
          </div>

          <div class="group-divider" />

          <div class="setting-row">
            <span class="m3-body-md font-weight-medium">{{ t('settings.themeMode') }}</span>
            <M3SegmentedButton
              :model-value="themeMode"
              size="sm"
              :options="[
                { value: 'system', label: t('settings.modeSystem'), icon: mdiThemeLightDark },
                { value: 'dark', label: t('settings.modeDark'), icon: mdiWeatherNight },
                { value: 'light', label: t('settings.modeLight'), icon: mdiWeatherSunny },
              ]"
              :aria-label="t('settings.themeMode')"
              @update:model-value="$emit('update:themeMode', $event)"
            />
          </div>

          <div class="group-divider" />

          <div class="setting-row">
            <span class="m3-body-md font-weight-medium">{{ t('settings.seedColor') }}</span>
            <div class="d-flex align-center ga-2">
              <v-tooltip v-for="s in SEED_PRESETS" :key="s.id" :text="t(`settings.seed_${s.id}`)" location="top">
                <template #activator="{ props: tipProps }">
                  <button
                    v-bind="tipProps"
                    type="button"
                    class="seed-swatch"
                    :class="{ active: seedHex.toLowerCase() === s.hex.toLowerCase() }"
                    :style="{ '--swatch': s.hex }"
                    :aria-label="t(`settings.seed_${s.id}`)"
                    @click="$emit('update:seedHex', s.hex)"
                  >
                    <v-icon
                      v-if="seedHex.toLowerCase() === s.hex.toLowerCase()"
                      :icon="mdiCheck"
                      size="15"
                      color="#FFFFFF"
                    />
                  </button>
                </template>
              </v-tooltip>

              <v-tooltip :text="t('settings.customColor')" location="top">
                <template #activator="{ props: tipProps }">
                  <label v-bind="tipProps" class="custom-swatch" :style="{ '--swatch': seedHex }">
                    <input
                      type="color"
                      :value="seedHex"
                      class="sr-color-input"
                      @input="$emit('update:seedHex', $event.target.value)"
                    />
                    <v-icon :icon="mdiPaletteOutline" size="15" />
                  </label>
                </template>
              </v-tooltip>
            </div>
          </div>
        </section>

        <!-- 2. Polling & Sampling -->
        <section class="setting-group">
          <div class="section-label">{{ t('settings.sectionPolling') }}</div>

          <div class="setting-row">
            <span class="m3-body-md font-weight-medium">{{ t('settings.interval') }}</span>
            <M3SegmentedButton
              :model-value="pollIntervalMs"
              size="sm"
              :options="[
                { value: 1000, label: '1s' },
                { value: 2000, label: '2s' },
                { value: 5000, label: '5s' },
              ]"
              :aria-label="t('settings.interval')"
              @update:model-value="$emit('update:pollIntervalMs', $event)"
            />
          </div>

          <div class="group-divider" />

          <div class="setting-row setting-row-switch">
            <div class="switch-copy">
              <div class="m3-body-md font-weight-medium">{{ t('settings.pausePolling') }}</div>
              <div class="m3-body-sm text-medium-emphasis mt-0.5">{{ t('settings.pausePollingHint') }}</div>
            </div>
            <M3Switch
              :model-value="paused"
              :aria-label="t('settings.pausePolling')"
              @update:model-value="$emit('update:paused', $event)"
            />
          </div>
        </section>

        <!-- 3. API Auth -->
        <section class="setting-group">
          <div class="d-flex align-center justify-space-between">
            <div class="section-label">{{ t('settings.sectionAuth') }}</div>
            <v-btn
              v-if="currentKey"
              size="x-small"
              variant="text"
              color="error"
              @click="clearKey"
            >
              {{ t('settings.clearKey') }}
            </v-btn>
          </div>

          <div class="auth-input-row">
            <div class="m3-input-box">
              <v-icon :icon="mdiKeyVariant" size="18" class="input-prefix-icon" />
              <input
                v-model="keyDraft"
                :type="showKey ? 'text' : 'password'"
                :placeholder="t('settings.apiKeyLabel')"
                autocomplete="off"
                class="m3-native-input"
                @keyup.enter="saveKey"
              />
              <v-tooltip :text="t(showKey ? 'settings.hideKey' : 'settings.showKey')" location="top">
                <template #activator="{ props: tipProps }">
                  <button
                    v-bind="tipProps"
                    type="button"
                    class="input-eye-btn"
                    :aria-label="t(showKey ? 'settings.hideKey' : 'settings.showKey')"
                    @click="showKey = !showKey"
                  >
                    <v-icon :icon="showKey ? mdiEyeOffOutline : mdiEyeOutline" size="18" />
                  </button>
                </template>
              </v-tooltip>
            </div>

            <v-btn
              height="48"
              variant="tonal"
              color="primary"
              class="px-5 font-weight-medium auth-save-btn"
              @click="saveKey"
            >
              {{ t('settings.saveKey') }}
            </v-btn>
          </div>

          <p class="m3-label-md text-medium-emphasis">
            {{ t('settings.apiKeyHint') }}
          </p>
        </section>
      </v-card-text>

      <!-- Footer -->
      <div class="d-flex justify-end px-6 pt-3 pb-5">
        <v-btn
          height="40"
          variant="flat"
          color="primary"
          class="px-7 font-weight-medium"
          @click="$emit('update:modelValue', false)"
        >
          {{ t('settings.close') }}
        </v-btn>
      </div>
    </v-card>
  </v-dialog>
</template>

<script setup>
import { ref, watch } from 'vue'
import {
  mdiCogOutline,
  mdiClose,
  mdiCheck,
  mdiThemeLightDark,
  mdiWeatherNight,
  mdiWeatherSunny,
  mdiPaletteOutline,
  mdiKeyVariant,
  mdiEyeOutline,
  mdiEyeOffOutline,
} from '@mdi/js'
import { SEED_PRESETS } from '../composables/useM3Theme.js'
import { useI18n } from '../composables/useI18n.js'
import M3SegmentedButton from './M3SegmentedButton.vue'
import M3Switch from './M3Switch.vue'

const { t } = useI18n()

const props = defineProps({
  modelValue: { type: Boolean, required: true },
  langSetting: { type: String, required: true },
  themeMode: { type: String, required: true },
  seedHex: { type: String, required: true },
  pollIntervalMs: { type: Number, required: true },
  paused: { type: Boolean, required: true },
  currentKey: { type: String, default: '' },
})

const emit = defineEmits([
  'update:modelValue',
  'update:langSetting',
  'update:themeMode',
  'update:seedHex',
  'update:pollIntervalMs',
  'update:paused',
  'save-key',
])

const keyDraft = ref(props.currentKey)
const showKey = ref(false)

watch(
  () => props.modelValue,
  (open) => {
    if (open) {
      keyDraft.value = props.currentKey
      showKey.value = false
    }
  }
)

function saveKey() {
  emit('save-key', (keyDraft.value || '').trim())
}

function clearKey() {
  keyDraft.value = ''
  emit('save-key', '')
}
</script>

<style scoped>
.settings-dialog {
  max-height: 88dvh;
  display: flex;
  flex-direction: column;
}

.settings-dialog :deep(.v-card-text) {
  overflow-y: auto;
  scrollbar-width: none;
}

.settings-dialog :deep(.v-card-text::-webkit-scrollbar) {
  display: none;
}

.dialog-icon-badge {
  width: 36px;
  height: 36px;
  border-radius: 12px;
  background: var(--m3-primary-container);
  color: var(--m3-on-primary-container);
  display: grid;
  place-items: center;
}

.setting-group {
  display: flex;
  flex-direction: column;
  gap: 12px;
  padding: 16px 18px;
  border-radius: 20px;
  background: var(--m3-surface-low);
}

.section-label {
  font-size: 11.5px;
  font-weight: 600;
  letter-spacing: 0.06em;
  text-transform: uppercase;
  color: var(--m3-primary);
}

.group-divider {
  height: 1px;
  background: color-mix(in srgb, var(--m3-outline-variant) 42%, transparent);
}

.setting-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 14px;
  flex-wrap: wrap;
}

.setting-row-switch {
  flex-wrap: nowrap;
}

.switch-copy {
  flex: 1;
  min-width: 0;
}

.seed-swatch {
  width: 30px;
  height: 30px;
  border-radius: 50%;
  border: 1px solid rgba(128, 128, 128, 0.25);
  padding: 0;
  cursor: pointer;
  background: var(--swatch);
  display: grid;
  place-items: center;
  transition: transform 180ms cubic-bezier(0.2, 0, 0, 1), box-shadow 180ms ease;
}

.seed-swatch:hover {
  transform: scale(1.12);
}

.seed-swatch.active {
  box-shadow: 0 0 0 2px var(--m3-surface-low), 0 0 0 4px var(--m3-on-surface);
}

.custom-swatch {
  position: relative;
  width: 28px;
  height: 28px;
  border-radius: 50%;
  background: var(--m3-surface-high);
  color: var(--m3-on-surface-variant);
  border: 1px dashed var(--m3-outline);
  display: grid;
  place-items: center;
  cursor: pointer;
}

.sr-color-input {
  position: absolute;
  inset: 0;
  opacity: 0;
  cursor: pointer;
  width: 100%;
  height: 100%;
}

/* Authentic Material Design 3 Outlined Input Field */
.auth-input-row {
  display: flex;
  align-items: center;
  gap: 10px;
  width: 100%;
  min-width: 0;
}

.m3-input-box {
  display: flex;
  align-items: center;
  flex: 1 1 auto;
  min-width: 0;
  width: 100%;
  height: 48px;
  min-height: 48px;
  padding: 0 10px 0 14px;
  gap: 8px;
  border-radius: 14px;
  border: 1.5px solid var(--m3-outline);
  background: var(--m3-surface-container);
  transition: border-color 180ms ease, box-shadow 180ms ease, background-color 180ms ease;
}

.auth-save-btn {
  flex-shrink: 0;
}

@media (max-width: 480px) {
  .auth-input-row {
    flex-direction: column;
    align-items: stretch;
  }
  .m3-input-box {
    flex: 0 0 auto;
    height: 48px;
  }
  .auth-save-btn {
    width: 100%;
  }
}

.m3-input-box:hover {
  border-color: var(--m3-on-surface);
}

.m3-input-box:focus-within {
  border-color: var(--m3-primary);
  box-shadow: 0 0 0 2px color-mix(in srgb, var(--m3-primary) 22%, transparent);
}

.input-prefix-icon {
  color: var(--m3-on-surface-variant);
  flex-shrink: 0;
}

.m3-native-input {
  flex: 1;
  min-width: 0;
  border: 0;
  outline: 0;
  background: transparent;
  color: var(--m3-on-surface);
  font-size: 14px;
}

.m3-native-input::placeholder {
  color: var(--m3-on-surface-variant);
  opacity: 0.72;
}

.input-eye-btn {
  width: 30px;
  height: 30px;
  border: 0;
  border-radius: 50%;
  background: transparent;
  color: var(--m3-on-surface-variant);
  display: grid;
  place-items: center;
  cursor: pointer;
  flex-shrink: 0;
  transition: background-color 160ms ease, color 160ms ease;
}

.input-eye-btn:hover {
  background: color-mix(in srgb, var(--m3-on-surface) 10%, transparent);
  color: var(--m3-on-surface);
}
</style>
