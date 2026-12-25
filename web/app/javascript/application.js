// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"
import "lexxy"
import { openDialog } from "dialog"

window.openDialog = openDialog

document.addEventListener("turbo:before-render", (event) => {
  event.detail.render = (currentBody, newBody) =>
    new Promise((resolve) => {
      setTimeout(() => {
        Turbo.morphBodyElements(currentBody, newBody)
        resolve()
      }, 0)
    })
})

customElements.whenDefined("lexxy-toolbar").then((Toolbar) => {
  Toolbar.prototype.requestOverflowRefresh = () => {}
  document.querySelectorAll("lexxy-toolbar .lexxy-editor__toolbar-overflow").forEach((el) => el.remove())
})
