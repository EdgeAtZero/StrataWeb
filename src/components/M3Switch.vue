<template>
  <button
    type="button"
    role="switch"
    class="m3-switch"
    :class="{ 'is-checked': modelValue }"
    :aria-checked="modelValue"
    :aria-label="ariaLabel"
    @click="$emit('update:modelValue', !modelValue)"
  >
    <span class="m3-switch-thumb">
      <v-icon v-if="modelValue" :icon="mdiCheck" size="14" class="thumb-icon" />
      <v-icon v-else :icon="mdiMinus" size="12" class="thumb-icon thumb-icon-off" />
    </span>
  </button>
</template>

<script setup>
import { mdiCheck, mdiMinus } from '@mdi/js'

defineProps({
  modelValue: { type: Boolean, required: true },
  ariaLabel: { type: String, default: '' },
})

defineEmits(['update:modelValue'])
</script>

<style scoped>
/* Official Material Design 3 Switch (52x32dp) */
.m3-switch {
  position: relative;
  display: inline-flex;
  align-items: center;
  width: 52px;
  height: 32px;
  padding: 0;
  border-radius: 9999px;
  border: 2px solid var(--m3-outline);
  background: var(--m3-surface-highest);
  cursor: pointer;
  flex-shrink: 0;
  transition: background-color 200ms cubic-bezier(0.2, 0, 0, 1),
    border-color 200ms cubic-bezier(0.2, 0, 0, 1);
}

.m3-switch:hover {
  border-color: var(--m3-on-surface-variant);
}

.m3-switch.is-checked {
  background: var(--m3-primary);
  border-color: var(--m3-primary);
}

.m3-switch:focus-visible {
  outline: 2px solid var(--m3-primary);
  outline-offset: 2px;
}

.m3-switch-thumb {
  position: absolute;
  left: 5px;
  width: 18px;
  height: 18px;
  border-radius: 50%;
  background: var(--m3-outline);
  color: var(--m3-surface-highest);
  display: grid;
  place-items: center;
  transition: transform 220ms cubic-bezier(0.2, 0, 0, 1),
    width 200ms cubic-bezier(0.2, 0, 0, 1),
    height 200ms cubic-bezier(0.2, 0, 0, 1),
    background-color 200ms ease,
    color 200ms ease;
}

.m3-switch:hover .m3-switch-thumb {
  background: var(--m3-on-surface-variant);
}

.m3-switch.is-checked .m3-switch-thumb {
  width: 24px;
  height: 24px;
  transform: translateX(17px);
  background: var(--m3-on-primary);
  color: var(--m3-primary);
}

.m3-switch:active .m3-switch-thumb {
  width: 26px;
  height: 26px;
}

.m3-switch.is-checked:active .m3-switch-thumb {
  transform: translateX(16px);
}

.thumb-icon {
  pointer-events: none;
}

.thumb-icon-off {
  opacity: 0.7;
}
</style>
