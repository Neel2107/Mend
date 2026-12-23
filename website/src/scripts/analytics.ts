import type { PostHog } from "posthog-js/dist/module.slim";
import { shown } from "./framed";

// Anonymous visit and click counts for this website. The app itself sends nothing.
// Without a key at build time nothing loads, so local builds and forks never report.
const KEY: string | undefined = import.meta.env.PUBLIC_POSTHOG_KEY;
const HOST: string = import.meta.env.PUBLIC_POSTHOG_HOST || "https://us.i.posthog.com";

type Click = { event: "install_copied" | "download_clicked" | "link_clicked"; url?: string };

function clickOf(target: Element): Click | null {
  if (target.closest("[data-copy]")) return { event: "install_copied" };

  const link = target.closest<HTMLAnchorElement>("a[href]");
  if (!link || link.origin === location.origin) return null;

  const event = link.pathname.endsWith("/releases/latest") ? "download_clicked" : "link_clicked";
  return { event, url: link.href };
}

function placeOf(target: Element) {
  const place = target.closest("[id], header, footer");
  return place?.id || place?.localName;
}

async function load(key: string): Promise<PostHog | null> {
  try {
    const { default: posthog } = await import("posthog-js/dist/module.slim");
    posthog.init(key, {
      api_host: HOST,
      defaults: "2026-08-30",
      // No cookies or storage. PostHog drops these events unless "Cookieless tracking" is on
      // in the project's web analytics settings.
      cookieless_mode: "always",
      person_profiles: "never",
      respect_dnt: true,
      autocapture: false,
      capture_dead_clicks: false,
      capture_exceptions: false,
      capture_heatmaps: false,
      capture_performance: false,
      disable_session_recording: true,
      disable_surveys: true,
      disable_product_tours: true,
      disable_conversations: true,
      disable_web_experiments: true,
      advanced_disable_feature_flags: true,
    });
    return posthog;
  } catch {
    return null;
  }
}

if (KEY) {
  const client = shown.then(() => load(KEY));

  document.addEventListener("click", ({ target }) => {
    const click = target instanceof Element ? clickOf(target) : null;
    if (!click) return;

    const { event, ...properties } = click;
    const place = placeOf(target as Element);
    // A beacon survives the page being replaced by the link.
    void client.then((posthog) =>
      posthog?.capture(event, { ...properties, place }, { send_instantly: true, transport: "sendBeacon" }),
    );
  });
}
