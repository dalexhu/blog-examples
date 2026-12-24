import { version } from './version.js'

// The version on the server if it is not the one this page was built with, otherwise null.
export async function newerVersion() {
  try {
    const response = await fetch('/version.json', { cache: 'no-store' })
    if (!response.ok) return null
    const latest = (await response.json()).version
    return latest && latest !== version ? latest : null
  } catch {
    return null // offline, or the server answered with index.html: say nothing
  }
}

// Ask when the user comes back to the tab, and only once for each version.
export function watchForUpdates(tell) {
  let told = null
  document.addEventListener('visibilitychange', async () => {
    if (document.visibilityState !== 'visible') return
    const latest = await newerVersion()
    if (latest && latest !== told) tell((told = latest))
  })
}
