import { Controller } from "@hotwired/stimulus"
import { repeatSuggestions } from "helpers/repeat_rules"
import { navigateCombobox } from "helpers/combobox"

export default class extends Controller {
  static targets = [ "trigger", "dialog", "textfield", "defaults", "results", "hint", "template" ]
  static values = { anchor: String }

  connect() {
    this.search()
  }

  toggle(event) {
    const open = event.newState === "open"
    if (this.hasTriggerTarget) {
      this.triggerTarget.setAttribute("aria-expanded", String(open))
    }
    if (!open) return

    this.textfieldTarget.value = ""
    this.search()
    this.textfieldTarget.focus()
  }

  close() {
    if (this.hasDialogTarget) {
      if (this.dialogTarget.matches(":popover-open")) {
        this.dialogTarget.hidePopover()
      } else if (this.dialogTarget.open) {
        this.dialogTarget.close()
      }
    }
    if (this.hasTriggerTarget) this.triggerTarget.focus()
  }

  search() {
    const query = this.textfieldTarget.value.trim()
    const options = repeatSuggestions(query, this.anchorValue)
    this.defaultsTarget.hidden = !!query
    this.resultsTarget.hidden = !query
    this.hintTarget.hidden = !query || options.length > 0
    this.resultsTarget.replaceChildren(...options.map(({ value, label }) => {
      const item = this.templateTarget.content.firstElementChild.cloneNode(true)
      item.querySelector("button").value = value
      item.querySelector("[data-repeat-label]").textContent = label
      return item
    }))
  }

  navigate(event) {
    if (event.isComposing || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return
    const list = this.defaultsTarget.hidden ? this.resultsTarget : this.defaultsTarget
    const buttons = [...list.querySelectorAll("button")]

    if (event.key === "Enter" && event.target === this.textfieldTarget) {
      event.preventDefault()
      if (buttons[0]) buttons[0].form.requestSubmit(buttons[0])
    } else if (["ArrowDown", "ArrowUp"].includes(event.key)) {
      event.preventDefault()
      const direction = event.key === "ArrowDown" ? "down" : "up"
      const index = navigateCombobox(buttons.indexOf(event.target), direction, buttons.length)
      const target = buttons[index] || this.textfieldTarget
      target.focus()
    } else if (event.key === "Escape") {
      event.preventDefault()
      event.stopPropagation()
      if (this.textfieldTarget.value.trim()) {
        this.textfieldTarget.value = ""
        this.search()
        this.textfieldTarget.focus()
      } else {
        this.close()
      }
    }
  }
}
