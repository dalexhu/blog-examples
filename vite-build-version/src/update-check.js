import { version } from './version.js'

// The version on the server if it is not the one this page was built with, otherwise null.
export async function newerVersion() {
  try {
    // BASE_URL is the path the app is served from, so this also works below /shop/
    const response = await fetch(`${import.meta.env.BASE_URL}version.json`, { cache: 'no-store' })
    if (!response.ok) return null
    const latest = (await response.json()).version
    return latest && latest !== version ? latest : null
  } catch {
    return null // offline, or the server answered with index.html: say nothing
  }
}

// Ask when the user comes back to the tab, and only once for each version,
// even if a rolling release makes the answers go back and forth.
export function watchForUpdates(tell) {
  const told = new Set()
  document.addEventListener('visibilitychange', async () => {
    if (document.visibilityState !== 'visible') return
    const latest = await newerVersion()
    if (!latest || told.has(latest)) return
    told.add(latest)
    tell(latest)
  })
}
