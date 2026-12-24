import { Controller } from "@hotwired/stimulus"
import { deadlineDates } from "helpers/deadline_dates"
import { navigateCombobox } from "helpers/combobox"

const fullDateLabel = new Intl.DateTimeFormat("en", {
  weekday: "short",
  month: "long",
  day: "numeric",
  year: "numeric",
  timeZone: "UTC",
})

const shortDateLabel = new Intl.DateTimeFormat("en", {
  month: "short",
  day: "numeric",
  timeZone: "UTC",
})

const shortDateWithYearLabel = new Intl.DateTimeFormat("en", {
  month: "short",
  day: "numeric",
  year: "numeric",
  timeZone: "UTC",
})

export default class extends Controller {
  static targets = [ "trigger", "dialog", "textfield", "defaults", "results", "hint", "template", "input", "label", "clear" ]
  static values = {
    today: String,
    mode: { type: String, default: "patch" },
    compact: { type: Boolean, default: false },
    placeholder: { type: String, default: "Add deadline" }
  }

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

  select(event) {
    if (this.modeValue !== "field") return
    event.preventDefault()

    const date = event.currentTarget.value || ""
    this.#applyDeadline(date)
    this.close()
  }

  search() {
    const query = this.textfieldTarget.value.trim()
    const dates = deadlineDates(query, this.todayValue)
    this.defaultsTarget.hidden = !!query
    this.resultsTarget.hidden = !query
    this.hintTarget.hidden = !query || dates.length > 0
    this.resultsTarget.replaceChildren(...dates.map((date) => {
      const item = this.templateTarget.content.firstElementChild.cloneNode(true)
      item.querySelector("button").value = date
      item.querySelector("[data-date-label]").textContent = fullDateLabel.format(new Date(`${date}T00:00:00Z`))
      return item
    }))
  }

  navigate(event) {
    if (event.isComposing || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return
    const list = this.defaultsTarget.hidden ? this.resultsTarget : this.defaultsTarget
    const buttons = [...list.querySelectorAll("li:not([hidden]) button")]

    if (event.key === "Enter" && event.target === this.textfieldTarget) {
      event.preventDefault()
      if (buttons[0]) {
        if (this.modeValue === "field") {
          buttons[0].click()
        } else {
          buttons[0].form.requestSubmit(buttons[0])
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

  #applyDeadline(isoDate) {
    if (this.hasInputTarget) this.inputTarget.value = isoDate
    if (this.hasClearTarget) this.clearTarget.hidden = !isoDate

    if (!this.hasLabelTarget) return

    if (!isoDate) {
      this.labelTarget.textContent = this.placeholderValue
      this.labelTarget.classList.add("picker-trigger-placeholder")
      this.labelTarget.removeAttribute("datetime")
      return
    }

    this.labelTarget.textContent = this.#formatLabel(isoDate)
    this.labelTarget.classList.remove("picker-trigger-placeholder")
  }

  #formatLabel(isoDate) {
    if (!this.compactValue) {
      return fullDateLabel.format(new Date(`${isoDate}T00:00:00Z`))
    }

    if (isoDate === this.todayValue) return "Today"
    const todayDate = new Date(`${this.todayValue}T00:00:00Z`)
    const tomorrow = new Date(todayDate)
    tomorrow.setUTCDate(tomorrow.getUTCDate() + 1)
    if (isoDate === tomorrow.toISOString().slice(0, 10)) return "Tomorrow"

    const date = new Date(`${isoDate}T00:00:00Z`)
    if (date.getUTCFullYear() === todayDate.getUTCFullYear()) {
      return shortDateLabel.format(date)
    }
    return shortDateWithYearLabel.format(date)
  }
}
