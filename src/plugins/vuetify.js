import 'vuetify/styles'
import { createVuetify } from 'vuetify'
import { md3 } from 'vuetify/blueprints'
import { aliases, mdi } from 'vuetify/iconsets/mdi-svg'

export const vuetify = createVuetify({
  blueprint: md3,
  icons: {
    defaultSet: 'mdi',
    aliases,
    sets: { mdi },
  },
  theme: {
    defaultTheme: 'm3',
    themes: {
      m3: {
        dark: true,
        colors: {
          background: '#111318',
          surface: '#1D2028',
          'surface-bright': '#333641',
          'surface-light': '#282B34',
          'surface-variant': '#282B34',
          'on-surface': '#E3E2E9',
          'on-surface-variant': '#C5C6D0',
          primary: '#B8C4FF',
          'on-primary': '#1F2C61',
          'primary-container': '#364379',
          'on-primary-container': '#DDE1FF',
          secondary: '#C3C5DD',
          'secondary-container': '#424659',
          'on-secondary-container': '#DFE1F9',
          tertiary: '#E5B8D7',
          'tertiary-container': '#5C3D54',
          'on-tertiary-container': '#FFD7F1',
          success: '#8FD9A8',
          warning: '#F5C375',
          error: '#FFB4AB',
          info: '#82D3E3',
        },
      },
    },
  },
  defaults: {
    VCard: {
      elevation: 0,
      rounded: 'xl',
    },
    VBtn: {
      rounded: 'pill',
    },
    VChip: {
      rounded: 'pill',
    },
  },
})
