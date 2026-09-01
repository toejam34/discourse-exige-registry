import Route from "@ember/routing/route";
import { ajax } from "discourse/lib/ajax";

export default class RegistryRoute extends Route {
  queryParams = {
    q: { refreshModel: true },
    side: { refreshModel: true },
    engine: { refreshModel: true },
    colour: { refreshModel: true },
    sort: { refreshModel: true },
    dir: { refreshModel: true },
    page: { refreshModel: true },
  };

  async model(params) {
    const page = Math.max(Number.parseInt(params.page, 10) || 1, 1);

    const result = await ajax("/registry.json", {
      data: {
        q: params.q || undefined,
        side: params.side || undefined,
        engine: params.engine || undefined,
        colour: params.colour || undefined,
        sort: params.sort || undefined,
        dir: params.dir || undefined,
        page,
      },
    });

    return {
      entries: result.entries || [],
      meta: result.meta || {},
    };
  }
}
