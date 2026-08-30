import Controller from "@ember/controller";
import { action } from "@ember/object";
import { debounce } from "@ember/runloop";
import { service } from "@ember/service";
import { tracked } from "@glimmer/tracking";
import AddEditEntryModal from "../components/modal/add-edit-entry-modal";

export default class RegistryController extends Controller {
  @service currentUser;
  @service modal;
  @service router;

  queryParams = ["q", "page", "side"];

  q = "";
  page = 1;
  side = "";

  @tracked searchValue = "";

  constructor(...args) {
    super(...args);
    this.searchValue = this.q || "";
  }

  get isFirstPage() {
    return Number(this.page) <= 1;
  }

  get isLastPage() {
    return Number(this.page) >= Number(this.model?.meta?.total_pages || 1);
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
        page: 1,
      },
    });
  }

  @action
  resetFilters() {
    this.searchValue = "";
    this.router.transitionTo("registry", {
      queryParams: { q: "", side: "", page: 1 },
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

  applySearch() {
    this.router.transitionTo("registry", {
      queryParams: {
        q: this.searchValue || "",
        side: this.side || "",
        page: 1,
      },
    });
  }
}
