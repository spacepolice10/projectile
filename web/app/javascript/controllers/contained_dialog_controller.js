import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["dialog", "backdrop", "trigger"];

  open() {
    if (!this.hasDialogTarget || this.dialogTarget.open) return;

    this.backdropTarget.hidden = false;
    this.triggerTarget.setAttribute("aria-expanded", "true");
    this.inertElements = [...this.element.children].filter(
      (element) => element !== this.dialogTarget && element !== this.backdropTarget && !element.inert
    );
    this.inertElements.forEach((element) => (element.inert = true));
    this.dialogTarget.show();
    this.dialogTarget.focus();
  }

  close(event) {
    if (!this.hasDialogTarget || !this.dialogTarget.open) return;

    event?.preventDefault();
    this.dialogTarget.close();
    this.reset();
  }

  reset() {
    this.backdropTarget.hidden = true;
    this.triggerTarget.setAttribute("aria-expanded", "false");
    this.inertElements?.forEach((element) => (element.inert = false));
    this.inertElements = [];
    if (this.triggerTarget.isConnected) this.triggerTarget.focus();
  }

  disconnect() {
    if (this.hasDialogTarget && this.dialogTarget.open) this.dialogTarget.close();
    this.inertElements?.forEach((element) => (element.inert = false));
  }
}
