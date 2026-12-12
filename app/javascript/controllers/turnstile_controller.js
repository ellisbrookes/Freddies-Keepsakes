import { Controller } from "@hotwired/stimulus"

// Shows Cloudflare Turnstile (the "verify you're human" box) in this element.
// Cloudflare's script is loaded once, the first time a form needs it, and the
// box is drawn on every visit, including Turbo page changes, where the
// script's own auto-render wouldn't run again.
let scriptLoading

function loadTurnstile(src) {
  if (window.turnstile) return Promise.resolve(window.turnstile)
  scriptLoading ||= new Promise((resolve, reject) => {
    const script = document.createElement("script")
    script.src = src
    script.async = true
    script.onload = () => resolve(window.turnstile)
    script.onerror = reject
    document.head.appendChild(script)
  })
  return scriptLoading
}

export default class extends Controller {
  static values = { siteKey: String, scriptUrl: String }

  async connect() {
    const turnstile = await loadTurnstile(this.scriptUrlValue)
    if (!this.element.isConnected) return

    const dark = document.documentElement.classList.contains("dark")
    this.widgetId = turnstile.render(this.element, {
      sitekey: this.siteKeyValue,
      theme: dark ? "dark" : "light",
      size: "flexible",
    })
  }

  disconnect() {
    if (this.widgetId !== undefined && window.turnstile) window.turnstile.remove(this.widgetId)
  }
}
