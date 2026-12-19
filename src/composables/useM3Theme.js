import { ref, computed, watchEffect, onMounted, onUnmounted } from 'vue'
import { useTheme } from 'vuetify'
import {
  argbFromHex,
  hexFromArgb,
  Hct,
  Blend,
  TonalPalette,
  SchemeTonalSpot,
  MaterialDynamicColors,
} from '@material/material-color-utilities'

export const SEED_PRESETS = [
  { id: 'indigo', label: '蓝紫 Indigo', hex: '#5B6BC0' },
  { id: 'sage', label: '鼠尾草绿 Sage', hex: '#4C7A43' },
  { id: 'terracotta', label: '暖陶土 Terracotta', hex: '#B85C38' },
  { id: 'ocean', label: '深海青 Ocean', hex: '#007B8A' },
]

function readSaved(key, fallback) {
  try {
    return localStorage.getItem(key) || fallback
  } catch (_) {
    return fallback
  }
}

export function buildM3Tokens(seedHex, isDark) {
  const sourceArgb = argbFromHex(seedHex)
  const hct = Hct.fromInt(sourceArgb)
  const scheme = new SchemeTonalSpot(hct, isDark, 0.0)
  const get = (role) => hexFromArgb(role.getArgb(scheme))

  // Harmonize semantic colors (success green & warning amber) toward the active M3 seed color
  const successPal = TonalPalette.fromInt(Blend.harmonize(argbFromHex('#2E7D32'), sourceArgb))
  const warningPal = TonalPalette.fromInt(Blend.harmonize(argbFromHex('#C77700'), sourceArgb))

  return {
    isDark,
    background: get(MaterialDynamicColors.surface),
    surface: get(MaterialDynamicColors.surface),
    surfaceLowest: get(MaterialDynamicColors.surfaceContainerLowest),
    surfaceLow: get(MaterialDynamicColors.surfaceContainerLow),
    surfaceContainer: get(MaterialDynamicColors.surfaceContainer),
    surfaceHigh: get(MaterialDynamicColors.surfaceContainerHigh),
    surfaceHighest: get(MaterialDynamicColors.surfaceContainerHighest),

    primary: get(MaterialDynamicColors.primary),
    onPrimary: get(MaterialDynamicColors.onPrimary),
    primaryContainer: get(MaterialDynamicColors.primaryContainer),
    onPrimaryContainer: get(MaterialDynamicColors.onPrimaryContainer),

    secondary: get(MaterialDynamicColors.secondary),
    onSecondary: get(MaterialDynamicColors.onSecondary),
    secondaryContainer: get(MaterialDynamicColors.secondaryContainer),
    onSecondaryContainer: get(MaterialDynamicColors.onSecondaryContainer),

    tertiary: get(MaterialDynamicColors.tertiary),
    onTertiary: get(MaterialDynamicColors.onTertiary),
    tertiaryContainer: get(MaterialDynamicColors.tertiaryContainer),
    onTertiaryContainer: get(MaterialDynamicColors.onTertiaryContainer),

    onSurface: get(MaterialDynamicColors.onSurface),
    onSurfaceVariant: get(MaterialDynamicColors.onSurfaceVariant),
    inverseSurface: get(MaterialDynamicColors.inverseSurface),
    inverseOnSurface: get(MaterialDynamicColors.inverseOnSurface),
    outline: get(MaterialDynamicColors.outline),
    outlineVariant: get(MaterialDynamicColors.outlineVariant),

    error: get(MaterialDynamicColors.error),
    errorContainer: get(MaterialDynamicColors.errorContainer),
    onErrorContainer: get(MaterialDynamicColors.onErrorContainer),

    // Seed-harmonized M3 tonal roles for success & warning
    success: hexFromArgb(successPal.tone(isDark ? 80 : 40)),
    successContainer: hexFromArgb(successPal.tone(isDark ? 30 : 90)),
    onSuccessContainer: hexFromArgb(successPal.tone(isDark ? 90 : 10)),
    warning: hexFromArgb(warningPal.tone(isDark ? 80 : 40)),
    warningContainer: hexFromArgb(warningPal.tone(isDark ? 30 : 90)),
    onWarningContainer: hexFromArgb(warningPal.tone(isDark ? 90 : 10)),
  }
}

export function useM3Theme() {
  const vuetifyTheme = useTheme()

  // Theme mode: 'system' (default) | 'dark' | 'light'
  const savedMode = readSaved('strata.m3.mode', 'system')
  const mode = ref(['system', 'dark', 'light'].includes(savedMode) ? savedMode : 'system')
  const seedHex = ref(readSaved('strata.m3.seedHex', SEED_PRESETS[0].hex))

  const mediaQuery =
    typeof window !== 'undefined' && window.matchMedia
      ? window.matchMedia('(prefers-color-scheme: dark)')
      : null
  const systemPrefersDark = ref(mediaQuery ? mediaQuery.matches : true)

  function onSystemThemeChange(e) {
    systemPrefersDark.value = e.matches
  }

  onMounted(() => {
    if (mediaQuery) {
      mediaQuery.addEventListener('change', onSystemThemeChange)
    }
  })

  onUnmounted(() => {
    if (mediaQuery) {
      mediaQuery.removeEventListener('change', onSystemThemeChange)
    }
  })

  const isDark = computed(() => {
    if (mode.value === 'dark') return true
    if (mode.value === 'light') return false
    return systemPrefersDark.value
  })

  const palette = computed(() => buildM3Tokens(seedHex.value, isDark.value))

  function setMode(next) {
    if (!['system', 'dark', 'light'].includes(next)) return
    mode.value = next
    try {
      localStorage.setItem('strata.m3.mode', next)
    } catch (_) {}
  }

  function cycleMode() {
    const order = ['system', 'dark', 'light']
    setMode(order[(order.indexOf(mode.value) + 1) % order.length])
  }

  function setSeedHex(hex) {
    if (!hex || !/^#[0-9a-fA-F]{6}$/.test(hex)) return
    seedHex.value = hex
    try {
      localStorage.setItem('strata.m3.seedHex', hex)
    } catch (_) {}
  }

  // Synchronize HCT-generated tokens to Vuetify 3 theme & CSS custom properties
  watchEffect(() => {
    const t = palette.value
    const themeObj = vuetifyTheme.themes.value.m3
    if (themeObj) {
      themeObj.dark = t.isDark
      Object.assign(themeObj.colors, {
        background: t.background,
        surface: t.surfaceContainer,
        'surface-bright': t.surfaceHighest,
        'surface-light': t.surfaceHigh,
        'surface-variant': t.surfaceHigh,
        'on-background': t.onSurface,
        'on-surface': t.onSurface,
        'on-surface-variant': t.onSurfaceVariant,
        primary: t.primary,
        'on-primary': t.onPrimary,
        'primary-container': t.primaryContainer,
        'on-primary-container': t.onPrimaryContainer,
        secondary: t.secondary,
        'on-secondary': t.onSecondary,
        'secondary-container': t.secondaryContainer,
        'on-secondary-container': t.onSecondaryContainer,
        tertiary: t.tertiary,
        'on-tertiary': t.onTertiary,
        'tertiary-container': t.tertiaryContainer,
        'on-tertiary-container': t.onTertiaryContainer,
        success: t.success,
        warning: t.warning,
        error: t.error,
        info: t.primary,
      })
    }

    if (typeof document !== 'undefined') {
      const root = document.documentElement
      root.style.colorScheme = t.isDark ? 'dark' : 'light'
      root.style.backgroundColor = t.background
      const metaTheme = document.querySelector('meta[name="theme-color"]')
      if (metaTheme) metaTheme.setAttribute('content', t.background)
      const cssMap = {
        '--m3-bg': t.background,
        '--m3-surface-lowest': t.surfaceLowest,
        '--m3-surface-low': t.surfaceLow,
        '--m3-surface-container': t.surfaceContainer,
        '--m3-surface-high': t.surfaceHigh,
        '--m3-surface-highest': t.surfaceHighest,
        '--m3-primary': t.primary,
        '--m3-on-primary': t.onPrimary,
        '--m3-primary-container': t.primaryContainer,
        '--m3-on-primary-container': t.onPrimaryContainer,
        '--m3-secondary': t.secondary,
        '--m3-secondary-container': t.secondaryContainer,
        '--m3-on-secondary-container': t.onSecondaryContainer,
        '--m3-tertiary': t.tertiary,
        '--m3-tertiary-container': t.tertiaryContainer,
        '--m3-on-tertiary-container': t.onTertiaryContainer,
        '--m3-on-surface': t.onSurface,
        '--m3-on-surface-variant': t.onSurfaceVariant,
        '--m3-inverse-surface': t.inverseSurface,
        '--m3-inverse-on-surface': t.inverseOnSurface,
        '--m3-outline': t.outline,
        '--m3-outline-variant': t.outlineVariant,
        '--m3-success': t.success,
        '--m3-success-container': t.successContainer,
        '--m3-on-success-container': t.onSuccessContainer,
        '--m3-warning': t.warning,
        '--m3-warning-container': t.warningContainer,
        '--m3-on-warning-container': t.onWarningContainer,
        '--m3-error': t.error,
        '--m3-error-container': t.errorContainer,
        '--m3-on-error-container': t.onErrorContainer,
      }
      for (const [k, v] of Object.entries(cssMap)) {
        root.style.setProperty(k, v)
      }
    }
  })

  return {
    mode,
    isDark,
    seedHex,
    palette,
    setMode,
    cycleMode,
    setSeedHex,
  }
}
