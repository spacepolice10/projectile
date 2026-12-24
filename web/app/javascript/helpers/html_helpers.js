export function parseHTMLFragment(html) {
  const template = document.createElement("template")
  template.innerHTML = html
  return template.content
}

export function insertHTMLFragment(fragment, container, top) {
  if (top) {
    container.prepend(fragment)
  } else {
    container.append(fragment)
  }
}

export function trimChildren(count, listContainer, scrollContainer, top) {
  const children = Array.from(listContainer.children)
  const elements = top ? children.slice(0, count) : children.slice(-count)

  keepScroll(scrollContainer, top, () => {
    for (const element of elements) {
      element.remove()
    }
  })
}

export async function keepScroll(container, top, fn) {
  pauseInertiaScroll(container)

  const scrollTop = container.scrollTop
  const scrollHeight = container.scrollHeight

  await fn()

  if (top) {
    container.scrollTop = scrollTop + (container.scrollHeight - scrollHeight)
  } else {
    container.scrollTop = scrollTop
  }
}

function pauseInertiaScroll(container) {
  container.style.overflow = "hidden"

  requestAnimationFrame(() => {
    container.style.overflow = ""
  })
}
