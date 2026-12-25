import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static classes = [ "enabled" ]
  static targets = [ "subscribeButton", "status" ]
  static values = {
    subscriptionsUrl: String,
    serviceWorkerUrl: { type: String, default: "/service-worker.js" }
  }

  async connect() {
    if (!this.#allowed || !this.#vapidPublicKey) return

    switch (Notification.permission) {
      case "default":
        this.#showPrompt()
        break
      case "granted": {
        const registration = await this.#getServiceWorkerRegistration()
        const subscription = await registration?.pushManager?.getSubscription()

        if (registration && subscription) {
          this.element.classList.add(this.enabledClass)
          this.element.hidden = true
        } else {
          this.#showPrompt()
        }
        break
      }
      case "denied":
        this.#showDenied()
        break
    }
  }

  async attemptToSubscribe() {
    if (!this.#allowed || !this.#vapidPublicKey) return

    const registration = await this.#getServiceWorkerRegistration() || await this.#registerServiceWorker()

    switch (Notification.permission) {
      case "denied":
        this.#showDenied()
        break
      case "granted":
        await this.#subscribe(registration)
        break
      case "default": {
        const permission = await Notification.requestPermission()
        if (permission === "granted") {
          await this.#subscribe(registration)
        } else if (permission === "denied") {
          this.#showDenied()
        }
        break
      }
    }
  }

  get #allowed() {
    return "serviceWorker" in navigator && "Notification" in window && "PushManager" in window
  }

  get #vapidPublicKey() {
    const key = document.querySelector("meta[name='vapid-public-key']")?.content
    return key ? this.#decodeBase64Url(key) : null
  }

  async #getServiceWorkerRegistration() {
    return navigator.serviceWorker.getRegistration("/")
  }

  async #registerServiceWorker() {
    await navigator.serviceWorker.register(this.serviceWorkerUrlValue, { scope: "/" })
    return navigator.serviceWorker.ready
  }

  async #subscribe(registration) {
    try {
      const subscription = await registration.pushManager.subscribe({
        userVisibleOnly: true,
        applicationServerKey: this.#vapidPublicKey
      })
      await this.#syncPushSubscription(subscription)
    } catch (error) {
      if (error.name === "AbortError") {
        this.#showUnavailable()
      } else {
        throw error
      }
    }
  }

  async #syncPushSubscription(subscription) {
    const { endpoint, keys: { p256dh, auth } } = subscription.toJSON()
    const csrfToken = document.querySelector("meta[name='csrf-token']")?.content

    const response = await fetch(this.subscriptionsUrlValue, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Accept": "application/json",
        ...(csrfToken ? { "X-CSRF-Token": csrfToken } : {})
      },
      body: JSON.stringify({
        push_subscription: {
          endpoint,
          p256dh_key: p256dh,
          auth_key: auth
        }
      })
    })

    if (response.ok) {
      this.element.classList.add(this.enabledClass)
      this.element.hidden = true
    } else {
      await subscription.unsubscribe()
      this.#showUnavailable()
    }
  }

  #showPrompt() {
    this.element.hidden = false
    if (this.hasSubscribeButtonTarget) this.subscribeButtonTarget.hidden = false
  }

  #showDenied() {
    this.element.hidden = false
    if (this.hasSubscribeButtonTarget) this.subscribeButtonTarget.hidden = true
    if (this.hasStatusTarget) {
      this.statusTarget.textContent = "Notifications are blocked in your browser settings."
    }
  }

  #showUnavailable() {
    this.element.hidden = false
    if (this.hasStatusTarget) {
      this.statusTarget.textContent = "Push notifications aren't available in this browser right now."
    }
  }

  #decodeBase64Url(base64Url) {
    const padding = "=".repeat((4 - (base64Url.length % 4)) % 4)
    const base64 = (base64Url + padding).replace(/-/g, "+").replace(/_/g, "/")
    const raw = window.atob(base64)
    return Uint8Array.from(raw, (char) => char.charCodeAt(0))
  }
}
