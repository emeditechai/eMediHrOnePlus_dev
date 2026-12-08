import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import { fileURLToPath } from 'node:url';

// One bundle for all HR screens, written into the MVC app (eMediHROne.Web/wwwroot/app). Each MVC page mounts the
// screen named in <div id="hr-root" data-page="...">; screens load on demand as separate chunks.
export default defineConfig({
  plugins: [react()],
  base: '/app/',
  build: {
    outDir: fileURLToPath(new URL('../src/eMediHROne.Web/wwwroot/app', import.meta.url)),
    emptyOutDir: true,
    sourcemap: false,
    cssCodeSplit: false,
    rollupOptions: {
      input: fileURLToPath(new URL('./src/main.jsx', import.meta.url)),
      output: {
        // React and the shared UI live in their own chunks: screens must not import the entry file, which the page
        // loads with a ?v= cache-buster (two URLs = two copies of React).
        manualChunks: (id) => (id.includes('node_modules') ? 'vendor' : id.includes('/src/lib/') ? 'shared' : undefined),
        entryFileNames: 'hr-app.js',
        chunkFileNames: 'chunks/[name]-[hash].js',
        assetFileNames: (a) => (a.name && a.name.endsWith('.css') ? 'hr-app.css' : 'assets/[name]-[hash][extname]')
      }
    }
  }
});
