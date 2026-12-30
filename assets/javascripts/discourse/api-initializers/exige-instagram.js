import { apiInitializer } from "discourse/lib/api";
import { i18n } from "discourse-i18n";
import { embedInstagramPosts } from "../lib/instagram-embed.js";

export default apiInitializer((api) => {
  api.decorateCookedElement((element) =>
    embedInstagramPosts(element, i18n("exige_instagram.embed_title"))
  );
});
