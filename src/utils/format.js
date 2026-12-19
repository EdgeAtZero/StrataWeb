export function fmtNum(n, digits = 1) {
  if (typeof n !== 'number' || !Number.isFinite(n)) return '—'
  return n.toLocaleString(undefined, {
    minimumFractionDigits: digits,
    maximumFractionDigits: digits,
  })
}

export function fmtInt(n) {
  if (typeof n !== 'number' || !Number.isFinite(n)) return '—'
  return Math.round(n).toLocaleString()
}

const TOKEN_UNITS = [
  { value: 1e18, suffix: 'E' },
  { value: 1e15, suffix: 'P' },
  { value: 1e12, suffix: 'T' },
  { value: 1e9, suffix: 'B' },
  { value: 1e6, suffix: 'M' },
  { value: 1e3, suffix: 'K' },
]

export function fmtTokens(n) {
  if (typeof n !== 'number' || !Number.isFinite(n)) return '—'
  const abs = Math.abs(n)
  for (const unit of TOKEN_UNITS) {
    if (abs >= unit.value) {
      return `${(n / unit.value).toFixed(2)}${unit.suffix}`
    }
  }
  return Math.round(n).toLocaleString()
}

export function fmtCtx(n) {
  if (typeof n !== 'number' || n <= 0) return ''
  if (n % 1024 === 0) return `${n / 1024}K`
  if (n >= 1000) return `${Math.round(n / 1000)}K`
  return `${n}`
}

export function formatClock(dateObj) {
  if (!dateObj) return ''
  return dateObj.toLocaleTimeString([], {
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
  })
}

export function formatUnixTime(sec) {
  if (!sec) return '—'
  return new Date(sec * 1000).toLocaleTimeString([], {
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
  })
}

export function hexAlpha(color, alpha) {
  if (!color || !color.startsWith('#') || color.length !== 7) return color
  const r = parseInt(color.slice(1, 3), 16)
  const g = parseInt(color.slice(3, 5), 16)
  const b = parseInt(color.slice(5, 7), 16)
  return `rgba(${r}, ${g}, ${b}, ${alpha})`
}
