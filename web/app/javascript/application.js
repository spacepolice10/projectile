// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"
import "lexxy"

const startViewTransition = document.startViewTransition?.bind(document)

if (startViewTransition) {
  const sheetLayout = window.matchMedia("(width <= 40rem)")

  document.startViewTransition = (callback) => {
    if (sheetLayout.matches) return startViewTransition(callback)

    const finished = Promise.resolve().then(callback)
    return { finished, ready: finished, updateCallbackDone: finished }
  }
}

let visitFromBack = false

document.addEventListener("turbo:click", (event) => {
  const label = event.target.closest("a")?.getAttribute("aria-label") || ""
  visitFromBack = label.startsWith("Back")
})

document.addEventListener("turbo:before-visit", (event) => {
  const action = event.detail.action
  const path = new URL(event.detail.url, location.origin).pathname
  const parts = path.split("/").filter(Boolean)
  const openingContent = !(parts[0] === "projects" && parts.length === 2 && parts[1] !== "new")
  const leavingContent = document.querySelector(".project-layout")?.dataset.mobileView === "content"
  const fromBack = visitFromBack
  visitFromBack = false
  const direction = action === "replace" ? "replace"
    : action === "restore" || fromBack || (leavingContent && !openingContent) ? "back"
    : "forward"

  document.documentElement.dataset.visitDirection = direction
})

const appendStream = Turbo.StreamActions.append
Turbo.StreamActions.append = function() {
  const incoming = this.templateContent.firstElementChild
  if (incoming?.id && document.getElementById(incoming.id)) return

  appendStream.call(this)
}
