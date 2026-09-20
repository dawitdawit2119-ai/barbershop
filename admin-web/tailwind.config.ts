import type { Config } from 'tailwindcss';

const config: Config = {
  content: ['./src/**/*.{js,ts,jsx,tsx,mdx}'],
  theme: {
    extend: {
      colors: {
        brand: {
          DEFAULT: '#b8860b',
          dim: 'rgba(184, 134, 11, 0.12)',
          glow: 'rgba(184, 134, 11, 0.22)',
          dark: '#96700a',
        },
        page: '#faf9f7',
        surface: {
          DEFAULT: '#ffffff',
          muted: '#f5f3ef',
          canvas: '#faf9f7',
        },
      },
      fontFamily: {
        sans: ['var(--font-sans)', 'system-ui', 'sans-serif'],
        display: ['var(--font-display)', 'system-ui', 'sans-serif'],
      },
      boxShadow: {
        card: '0 1px 3px rgba(28, 25, 23, 0.04), 0 8px 24px rgba(28, 25, 23, 0.06)',
        glow: '0 0 0 1px rgba(184, 134, 11, 0.12), 0 8px 24px rgba(184, 134, 11, 0.1)',
        'gold-lg': '0 8px 28px rgba(184, 134, 11, 0.18)',
        float: '0 16px 40px rgba(28, 25, 23, 0.1)',
      },
    },
  },
  plugins: [],
};

export default config;
