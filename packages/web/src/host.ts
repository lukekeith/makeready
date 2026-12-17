declare global {
  interface Window {
    webkit?: { messageHandlers?: { lessonPreview?: { postMessage(message: unknown): void } } }
  }
}

/** D23: the only messages the page sends to the app. A browser with no host ignores them. */
export function postToHost(message: { type: 'close' | 'expired' }): void {
  window.webkit?.messageHandlers?.lessonPreview?.postMessage(message)
}
