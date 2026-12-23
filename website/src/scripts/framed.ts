// itsneel.com opens this site in a window over its own page.
const framed = window.parent !== window;

/** Resolves once somebody can see the page. In a window it loads early, on hover, before the window opens. */
export const shown = framed
  ? new Promise<void>((resolve) => {
      window.addEventListener("message", ({ data }) => {
        if (data === "window-shown") resolve();
      });
    })
  : Promise.resolve();

if (framed) {
  // Keys pressed in a frame never reach the page around it, so pass Esc on.
  window.addEventListener("keydown", (event) => {
    if (event.key === "Escape" && !event.defaultPrevented) window.parent.postMessage("close-window", "*");
  });
}
