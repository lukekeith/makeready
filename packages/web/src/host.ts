declare global {
  interface Window {
    webkit?: { messageHandlers?: { lessonPreview?: { postMessage(message: unknown): void } } }
  }
}

/** D23: the only messages the page sends to the app. A browser with no host ignores them. */
export function postToHost(message: { type: 'close' | 'expired' }): void {
  window.webkit?.messageHandlers?.lessonPreview?.postMessage(message)
}

/** D14: true inside the app's web view, where `lessonPreview` is registered; false in a browser. */
export function hasHost(): boolean {
  return Boolean(window.webkit?.messageHandlers?.lessonPreview)
}
