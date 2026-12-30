const ORIGIN = "https://www.instagram.com";
const POST_PATH = /^\/(?:[\w.]+\/)?(p|reel|tv)\/([\w-]+)\/?$/;

export function embedUrl(href) {
  let url;
  try {
    url = new URL(href);
  } catch {
    return null;
  }

  const match = url.origin === ORIGIN && url.pathname.match(POST_PATH);
  return match ? `${ORIGIN}/${match[1]}/${match[2]}/embed/captioned/` : null;
}

// Instagram's frame reports its height, as its own embed script expects.
export function reportedHeight(event) {
  if (event.origin !== ORIGIN || typeof event.data !== "string") {
    return null;
  }

  try {
    const message = JSON.parse(event.data);
    const height = Number(message.details?.height);
    return message.type === "MEASURE" && height > 0 ? height : null;
  } catch {
    return null;
  }
}

export function embedInstagramPosts(element, title) {
  const frames = [];

  element.querySelectorAll("[data-wrap='instagram-post']").forEach((wrap) => {
    const src = embedUrl(wrap.querySelector("a")?.href);
    if (!src) {
      return;
    }

    const frame = document.createElement("iframe");
    frame.className = "instagram-post-embed";
    frame.loading = "lazy";
    frame.allowFullscreen = true;
    frame.title = title;
    frame.src = src;
    wrap.prepend(frame);
    frames.push(frame);
  });

  if (!frames.length) {
    return;
  }

  const onMessage = (event) => {
    const frame = frames.find((f) => f.contentWindow === event.source);
    const height = frame && reportedHeight(event);
    if (height) {
      frame.style.height = `${height}px`;
    }
  };

  window.addEventListener("message", onMessage);
  return () => window.removeEventListener("message", onMessage);
}
