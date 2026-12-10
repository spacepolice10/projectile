import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  #observer;

  connect() {
    if (!("IntersectionObserver" in window)) return;

    this.#observer = new IntersectionObserver((entries) => {
      if (this.#observer && entries.some((entry) => entry.isIntersecting)) {
        this.stopObserving();
        this.element.click();
      }
    });
    this.#observer.observe(this.element);
  }

  disconnect() {
    this.stopObserving();
  }

  stopObserving() {
    this.#observer?.disconnect();
    this.#observer = null;
  }
}
