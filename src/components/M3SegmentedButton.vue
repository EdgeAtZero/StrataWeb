<template>
  <div
    class="m3-segmented"
    :class="[`size-${size}`]"
    role="radiogroup"
    :aria-label="ariaLabel"
  >
    <button
      v-for="opt in options"
      :key="String(opt.value)"
      type="button"
      role="radio"
      class="m3-seg-item tabular"
      :class="{ 'is-selected': modelValue === opt.value }"
      :aria-checked="modelValue === opt.value"
      @click="$emit('update:modelValue', opt.value)"
    >
      <v-icon
        v-if="modelValue === opt.value && showCheck"
        :icon="mdiCheck"
        :size="size === 'sm' ? 14 : 16"
        class="seg-check"
      />
      <v-icon
        v-else-if="opt.icon"
        :icon="opt.icon"
        :size="size === 'sm' ? 14 : 16"
        class="seg-icon"
      />
      <span>{{ opt.label }}</span>
    </button>
  </div>
</template>

<script setup>
import { mdiCheck } from '@mdi/js'

defineProps({
  modelValue: { type: [String, Number], required: true },
  options: { type: Array, required: true }, // [{ value, label, icon? }]
  size: { type: String, default: 'md' }, // 'sm' | 'md'
  showCheck: { type: Boolean, default: true },
  ariaLabel: { type: String, default: '' },
})

defineEmits(['update:modelValue'])
</script>

<style scoped>
/* Authentic Material Design 3 Outlined Segmented Button */
.m3-segmented {
  display: inline-flex;
  align-items: stretch;
  border-radius: 9999px;
  border: 1px solid var(--m3-outline);
  overflow: hidden;
  background: var(--m3-surface-low);
  user-select: none;
}

.m3-segmented.size-sm {
  height: 34px;
}

.m3-segmented.size-md {
  height: 40px;
}

.m3-seg-item {
  position: relative;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  border: 0;
  margin: 0;
  padding: 0 16px;
  background: transparent;
  color: var(--m3-on-surface);
  font-size: 14px;
  font-weight: 500;
  letter-spacing: 0.01em;
  cursor: pointer;
  white-space: nowrap;
  transition: background-color 180ms cubic-bezier(0.2, 0, 0, 1),
    color 180ms cubic-bezier(0.2, 0, 0, 1);
}

.size-sm .m3-seg-item {
  padding: 0 13px;
  font-size: 13px;
}

/* 1px Material 3 vertical divider between segments */
.m3-seg-item + .m3-seg-item {
  border-left: 1px solid var(--m3-outline);
}

/* M3 State Layer on hover & active */
.m3-seg-item:not(.is-selected):hover {
  background: color-mix(in srgb, var(--m3-on-surface) 9%, transparent);
}

.m3-seg-item:not(.is-selected):active {
  background: color-mix(in srgb, var(--m3-on-surface) 15%, transparent);
}

/* Selected M3 Secondary Container fill */
.m3-seg-item.is-selected {
  background: var(--m3-secondary-container);
  color: var(--m3-on-secondary-container);
  font-weight: 600;
}

.m3-seg-item.is-selected:hover {
  background: color-mix(in srgb, var(--m3-secondary-container) 90%, var(--m3-on-secondary-container) 10%);
}

.m3-seg-item:focus-visible {
  outline: 2px solid var(--m3-primary);
  outline-offset: -2px;
  z-index: 1;
}

.seg-check,
.seg-icon {
  flex-shrink: 0;
}
</style>
