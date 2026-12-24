// Used by the entry and by every page, so it ends up in the entry chunk.
export const title = (text) => text.replace(/^./, (c) => c.toUpperCase())
