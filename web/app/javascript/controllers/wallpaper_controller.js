import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  submit(event) {
    const wallpaper = event.target.value
    if (wallpaper) document.body.dataset.wallpaper = wallpaper
    this.element.requestSubmit()
  }
}
