import Controller from "@ember/controller";
import { action } from "@ember/object";
import { debounce } from "@ember/runloop";
import { service } from "@ember/service";
import { tracked } from "@glimmer/tracking";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import AddEditEntryModal from "../components/modal/add-edit-entry-modal";
import { registryOptions } from "../lib/registry-options";

export default class RegistryController extends Controller {
  @service currentUser;
  @service modal;
  @service router;
  @service siteSettings;

  queryParams = ["q", "page", "side", "engine", "colour", "sort", "dir"];

  q = "";
  page = 1;
  side = "";
  engine = "";
  colour = "";
  sort = "updated_at";
  dir = "desc";

  @tracked searchValue = "";

  constructor(...args) {
    super(...args);
    this.searchValue = this.q || "";
  }

  get engineOptions() {
    return registryOptions(
      this.siteSettings.exige_registry_engine_options,
      this.engine
    );
  }

  get colourOptions() {
    return registryOptions(
      this.siteSettings.exige_registry_colour_options,
      this.colour
    );
  }

  get isFirstPage() {
    return Number(this.page) <= 1;
  }

  get isLastPage() {
    return Number(this.page) >= Number(this.model?.meta?.total_pages || 1);
  }

  get buildNumberSortIndicator() {
    if (this.sort !== "build_number") {
      return "";
    }
    return this.dir === "asc" ? " ▲" : " ▼";
  }

  @action
  onSearch(event) {
    this.searchValue = event.target.value;
    debounce(this, this.applySearch, 400);
  }

  @action
  onSideChange(event) {
    this.router.transitionTo("registry", {
      queryParams: {
        q: this.q || "",
        side: event.target.value || "",
        engine: this.engine || "",
        colour: this.colour || "",
        page: 1,
      },
    });
  }

  @action
  onEngineChange(event) {
    this.router.transitionTo("registry", {
      queryParams: {
        q: this.q || "",
        side: this.side || "",
        engine: event.target.value || "",
        colour: this.colour || "",
        page: 1,
      },
    });
  }

  @action
  onColourChange(event) {
    this.router.transitionTo("registry", {
      queryParams: {
        q: this.q || "",
        side: this.side || "",
        engine: this.engine || "",
        colour: event.target.value || "",
        page: 1,
      },
    });
  }

  @action
  resetFilters() {
    this.searchValue = "";
    this.router.transitionTo("registry", {
      queryParams: { q: "", side: "", engine: "", colour: "", sort: "updated_at", dir: "desc", page: 1 },
    });
  }

  @action
  toggleSortByBuildNumber() {
    const nextDir = this.sort === "build_number" && this.dir === "asc" ? "desc" : "asc";
    this.router.transitionTo("registry", {
      queryParams: { sort: "build_number", dir: nextDir, page: 1 },
    });
  }

  @action
  previousPage() {
    if (!this.isFirstPage) {
      this.router.transitionTo("registry", {
        queryParams: { page: Number(this.page) - 1 },
      });
    }
  }

  @action
  nextPage() {
    if (!this.isLastPage) {
      this.router.transitionTo("registry", {
        queryParams: { page: Number(this.page) + 1 },
      });
    }
  }

  @action
  openRegisterModal() {
    this.modal.show(AddEditEntryModal, {
      model: {
        entry: null,
        onSuccess: () => this.router.refresh(),
      },
    });
  }

  @action
  openEditModal(entry) {
    this.modal.show(AddEditEntryModal, {
      model: {
        entry,
        onSuccess: () => this.router.refresh(),
      },
    });
  }

  @action
  async claimEntry(entry) {
    if (!window.confirm(`Claim build number ${entry.build_number} as yours?`)) {
      return;
    }

    try {
      await ajax(`/registry/${entry.id}/claim.json`, { type: "POST" });
      this.router.refresh();
    } catch (error) {
      popupAjaxError(error);
    }
  }

  @action
  async releaseEntry(entry) {
    if (!window.confirm(`Release build number ${entry.build_number} back to Unclaimed?`)) {
      return;
    }

    try {
      await ajax(`/registry/${entry.id}/release.json`, { type: "POST" });
      this.router.refresh();
    } catch (error) {
      popupAjaxError(error);
    }
  }

  applySearch() {
    this.router.transitionTo("registry", {
      queryParams: {
        q: this.searchValue || "",
        side: this.side || "",
        engine: this.engine || "",
        colour: this.colour || "",
        page: 1,
      },
    });
  }
}
