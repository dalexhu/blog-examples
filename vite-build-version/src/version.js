// VERSION_IN=code: Vite replaces __APP_VERSION__ with the version, inside the JavaScript.
// VERSION_IN=html: the version is a <meta> tag in index.html, and the JavaScript never changes.
export const version =
  typeof __APP_VERSION__ === 'undefined'
    ? document.querySelector('meta[name="app-version"]')?.content ?? 'dev'
    : __APP_VERSION__
