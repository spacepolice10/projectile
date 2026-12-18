// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"
import "lexxy"

const appendStream = Turbo.StreamActions.append
Turbo.StreamActions.append = function() {
  const incoming = this.templateContent.firstElementChild
  if (incoming?.id && document.getElementById(incoming.id)) return

  appendStream.call(this)
}

customElements.whenDefined("lexxy-toolbar").then((Toolbar) => {
  Toolbar.prototype.requestOverflowRefresh = () => {}
  document.querySelectorAll("lexxy-toolbar .lexxy-editor__toolbar-overflow").forEach((el) => el.remove())
})
