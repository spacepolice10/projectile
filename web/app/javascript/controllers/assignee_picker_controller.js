import { Controller } from "@hotwired/stimulus"
import { navigateCombobox } from "helpers/combobox"

export default class extends Controller {
  static targets = [ "trigger", "triggerAvatar", "triggerName", "dialog", "textfield", "list", "hint", "input" ]
  static values = {
    selectedId: String,
    mode: { type: String, default: "field" }
  }

  connect() {
    if (this.modeValue === "field" && this.hasSelectedIdValue) {
      this.#applySelection(this.selectedIdValue)
    }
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

  select(event) {
    const id = event.currentTarget.dataset.assigneeId ?? ""
    this.#applySelection(id)
    this.close()
  }

  choosePatch(event) {
    if ((event.currentTarget.dataset.assigneeId ?? "") === this.selectedIdValue) {
      event.preventDefault()
      this.close()
    }
  }

  search() {
    const query = this.textfieldTarget.value.trim().toLowerCase()
    let visibleCount = 0

    for (const item of this.listTarget.querySelectorAll("li")) {
      const button = item.querySelector("button")
      const matches = !query || (button?.dataset.searchText || "").includes(query)
      item.hidden = !matches
      if (matches) visibleCount += 1
    }

    this.hintTarget.hidden = visibleCount > 0
  }

  navigate(event) {
    if (event.isComposing || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return
    const buttons = [...this.listTarget.querySelectorAll("li:not([hidden]) button")]

    if (event.key === "Enter" && event.target === this.textfieldTarget) {
      event.preventDefault()
      if (buttons[0]) {
        if (this.modeValue === "patch") {
          if ((buttons[0].dataset.assigneeId ?? "") === this.selectedIdValue) {
            this.close()
          } else {
            buttons[0].form.requestSubmit(buttons[0])
          }
        } else {
          buttons[0].click()
        }
      }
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

  #applySelection(id) {
    const buttons = [...this.listTarget.querySelectorAll("button[data-assignee-id]")]
    const selected = buttons.find((button) => (button.dataset.assigneeId ?? "") === String(id))
    if (!selected) return

    this.selectedIdValue = String(id)
    if (this.hasInputTarget) this.inputTarget.value = String(id)

    const name = selected.querySelector(".project-picker-name")?.textContent
    if (this.hasTriggerNameTarget && name !== undefined) {
      this.triggerNameTarget.textContent = name
      this.triggerNameTarget.classList.toggle("picker-trigger-placeholder", !id)
    }

    const avatar = selected.querySelector(".project-picker-avatar")
    if (this.hasTriggerAvatarTarget && avatar) {
      this.triggerAvatarTarget.replaceChildren(...[...avatar.childNodes].map((node) => node.cloneNode(true)))
    }

    for (const button of buttons) {
      const isSelected = button === selected
      button.setAttribute("aria-pressed", String(isSelected))
      const check = button.querySelector(".project-picker-check")
      if (check) check.hidden = !isSelected
    }
  }
}
