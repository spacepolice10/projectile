import { Controller } from "@hotwired/stimulus"

const MAX_SCROLL_ENTRIES = 50
const historyStack = []
const scrollPositions = new Map()
let currentRestorationId = null
let pendingAction = null

function restorationId() {
  return window.history.state?.turbo?.restorationIdentifier ?? null
}

function isScrollableContainer(element) {
  if (!element) return false
  const { overflowY } = window.getComputedStyle(element)
  return overflowY === "auto" || overflowY === "scroll"
}

function saveScroll() {
  const id = currentRestorationId ?? restorationId()
  const container = document.querySelector(".project-content")
  if (!id || !isScrollableContainer(container)) return

  scrollPositions.delete(id)
  scrollPositions.set(id, { top: container.scrollTop, left: container.scrollLeft })
  if (scrollPositions.size > MAX_SCROLL_ENTRIES) {
    scrollPositions.delete(scrollPositions.keys().next().value)
  }
}

function restoreScroll() {
  if (pendingAction !== "restore") return

  const saved = scrollPositions.get(restorationId())
  const container = document.querySelector(".project-content")
  if (!saved || !isScrollableContainer(container)) return

  container.scrollTo(saved.left, saved.top)
}

function syncHistory() {
  const href = window.location.href
  currentRestorationId = restorationId()

  if (historyStack.length === 0) {
    historyStack.push(href)
  } else if (pendingAction === "replace") {
    historyStack[historyStack.length - 1] = href
  } else if (pendingAction === "restore") {
    if (historyStack.length > 1 && historyStack[historyStack.length - 2] === href) {
      historyStack.pop()
    } else if (historyStack[historyStack.length - 1] !== href) {
      historyStack.push(href)
    }
  } else if (historyStack[historyStack.length - 1] !== href) {
    historyStack.push(href)
  }

  pendingAction = null
}

function previousUrlString() {
  if (window.navigation?.currentEntry) {
    const index = window.navigation.currentEntry.index
    return index > 0 ? window.navigation.entries()[index - 1]?.url : null
  }

  if (historyStack.length > 1) {
    return historyStack[historyStack.length - 2]
  }

  return document.referrer || null
}

function canNavigateBack() {
  const prevString = previousUrlString()
  if (!prevString) return false

  let prev
  try {
    prev = new URL(prevString)
  } catch {
    return false
  }

  if (prev.origin !== window.location.origin) return false
  if (prev.href === window.location.href) return false
  if (/\/(new|edit)$/.test(prev.pathname)) return false

  const currentPath = window.location.pathname.replace(/\/$/, "")
  if (currentPath && prev.pathname.startsWith(`${currentPath}/`)) return false

  return true
}

document.addEventListener("turbo:before-visit", saveScroll)
document.addEventListener("turbo:before-cache", saveScroll)
document.addEventListener("turbo:visit", (event) => {
  pendingAction = event.detail.action
})
document.addEventListener("turbo:render", restoreScroll)
document.addEventListener("turbo:load", syncHistory)

export default class extends Controller {
  go(event) {
    if (event.defaultPrevented || event.button !== 0) return
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return

    const link = event.target.closest('header.page-header > a:has([data-icon="arrow-left"])')
    if (!link) return
    if (!canNavigateBack()) return

    event.preventDefault()
    window.history.back()
  }
}
