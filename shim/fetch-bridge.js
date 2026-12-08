(() => {
  const pageFetch = window.fetch.bind(window)
  window.fetch = (input, init) => {
    const tauriFetch = window.__TAURI__?.http?.fetch
    if (!tauriFetch) return pageFetch(input, init)
    const url = new URL(input instanceof Request ? input.url : String(input), location.href)
    const external =
      (url.protocol === 'https:' || url.protocol === 'http:') &&
      url.origin !== location.origin &&
      !url.hostname.endsWith('.localhost') // Tauri's own IPC host on Windows; routing it here would recurse
    return external ? tauriFetch(input, init) : pageFetch(input, init)
  }
})()
