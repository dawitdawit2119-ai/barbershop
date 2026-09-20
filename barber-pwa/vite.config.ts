import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import { VitePWA } from 'vite-plugin-pwa';

export default defineConfig({
  plugins: [
    react(),
    VitePWA({
      registerType: 'autoUpdate',
      includeAssets: ['icon.svg'],
      manifest: {
        name: 'Kemekem Barber',
        short_name: 'Barber',
        description: 'Offline-capable barber workspace for Kemekem Grooming',
        theme_color: '#FFC107',
        background_color: '#0a0a0a',
        display: 'standalone',
        start_url: '/',
        icons: [
          { src: 'icon.svg', sizes: '192x192', type: 'image/svg+xml', purpose: 'any' },
          { src: 'icon.svg', sizes: '512x512', type: 'image/svg+xml', purpose: 'maskable' },
        ],
      },
      workbox: {
        globPatterns: ['**/*.{js,css,html,svg,ico,png,woff2}'],
        runtimeCaching: [
          {
            urlPattern: /^http:\/\/localhost:8080\/api\/v1\/appointments\/barber\/.*/i,
            handler: 'NetworkFirst',
            options: {
              cacheName: 'barber-appointments',
              networkTimeoutSeconds: 5,
              expiration: { maxEntries: 20, maxAgeSeconds: 3600 },
            },
          },
          {
            urlPattern: /^http:\/\/localhost:8080\/api\/v1\/liveshop\/.*/i,
            handler: 'NetworkFirst',
            options: {
              cacheName: 'live-shop',
              networkTimeoutSeconds: 5,
              expiration: { maxEntries: 5, maxAgeSeconds: 300 },
            },
          },
        ],
      },
    }),
  ],
  server: { port: 3001 },
});
