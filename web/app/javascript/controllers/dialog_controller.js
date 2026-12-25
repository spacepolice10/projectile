import { Controller } from "@hotwired/stimulus"
import { closeAllDialogs, closeTopDialog, isMobileViewport, openDialog } from "dialog"

export default class extends Controller {
  disconnect() {
    closeAllDialogs({ instant: true })
  }

  intercept(event) {
    if (event.defaultPrevented || event.button !== 0) return
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return

    const trigger = event.target.closest("[data-dialog]")
    if (!trigger) return
    if (trigger.dataset.dialogDesktopOnly === "true" && isMobileViewport()) return

    const id = trigger.dataset.dialogId || trigger.getAttribute("aria-controls") || undefined
    if (id && document.querySelector(`#${CSS.escape(id)}[data-open="true"]`)) {
      event.preventDefault()
      return
    }

    const content = this.#resolveContent(trigger)
    if (!content) return

    event.preventDefault()

    const expandedTriggers = this.#expandedTriggersFor(trigger, id)
    expandedTriggers.forEach((el) => el.setAttribute("aria-expanded", "true"))

    const stash = this.#stashElement(trigger.dataset.dialogStash)

    let media = null
    let onMediaChange = null

    const handle = openDialog(content, {
      position: trigger.dataset.dialogPosition || "bottom",
      mobilePosition: trigger.dataset.dialogMobilePosition || undefined,
      halfSnap: trigger.dataset.dialogHalfSnap === "true",
      scrollPadding: trigger.dataset.dialogScrollPadding,
      stacking: trigger.dataset.dialogStacking ?? null,
      id,
      className: trigger.dataset.dialogClass || undefined,
      label: trigger.dataset.dialogLabel || trigger.getAttribute("aria-label") || undefined,
      onClose: () => {
        if (media && onMediaChange) media.removeEventListener("change", onMediaChange)
        expandedTriggers.forEach((el) => el.setAttribute("aria-expanded", "false"))
        stash?.restore()
      },
    })

    if (!handle) {
      expandedTriggers.forEach((el) => el.setAttribute("aria-expanded", "false"))
      stash?.restore()
      return
    }

    const closeAbove = trigger.dataset.dialogCloseAbove
    if (closeAbove) {
      media = window.matchMedia(closeAbove)
      onMediaChange = () => {
        if (media.matches && handle.isOpen()) handle.close()
      }
      media.addEventListener("change", onMediaChange)
    }
  }

  close(event) {
    event?.preventDefault()
    closeTopDialog()
  }

  closeAll(event) {
    const instant = event?.type === "turbo:before-cache"
    closeAllDialogs({ instant })
  }

  #resolveContent(trigger) {
    const templateSelector = trigger.dataset.dialogTemplate
    if (templateSelector) {
      return document.querySelector(templateSelector)
    }

    const src = trigger.dataset.dialogSrc || trigger.getAttribute("href")
    if (!src) return null

    const frame = document.createElement("turbo-frame")
    frame.id = trigger.dataset.dialogFrame || "dialog_frame"
    frame.setAttribute("src", src)
    return frame
  }

  #expandedTriggersFor(trigger, id) {
    if (id) {
      const matching = [ ...document.querySelectorAll(`[aria-controls="${CSS.escape(id)}"][aria-expanded]`) ]
      if (matching.length > 0) return matching
    }
    return trigger.hasAttribute("aria-expanded") ? [ trigger ] : []
  }

  #stashElement(selector) {
    if (!selector) return null
    const element = document.querySelector(selector)
    if (!element || !element.parentNode) return null

    const anchor = document.createComment("dialog-stashed")
    element.replaceWith(anchor)

    return {
      restore: () => {
        if (anchor.isConnected) anchor.replaceWith(element)
      },
    }
  }
}
