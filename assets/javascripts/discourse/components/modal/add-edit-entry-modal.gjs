import { on } from "@ember/modifier";
import Component from "@glimmer/component";
import { action } from "@ember/object";
import { tracked } from "@glimmer/tracking";
import didInsert from "@ember/render-modifiers/modifiers/did-insert";
import DButton from "discourse/components/d-button";
import DModal from "discourse/components/d-modal";
import DModalCancel from "discourse/components/d-modal-cancel";
import i18n from "discourse/helpers/i18n";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";

export default class AddEditEntryModal extends Component {
  @tracked buildNumber = this.args.model?.entry?.build_number ?? "";
  @tracked side = this.args.model?.entry?.side ?? "";
  @tracked engine = this.args.model?.entry?.engine ?? "";
  @tracked colour = this.args.model?.entry?.colour ?? "";
  @tracked notes = this.args.model?.entry?.notes ?? "";
  @tracked newOwnerUsername = "";
  @tracked isSaving = false;
  @tracked isReassigning = false;
  @tracked errorMessage = "";

  get isEditing() {
    return Boolean(this.args.model?.entry?.id);
  }

  get isOtherEngine() {
    return this.engine === "Other";
  }

  get titleKey() {
    return this.isEditing
      ? "exige_registry.modal.title_edit"
      : "exige_registry.modal.title_new";
  }

  <template>
    <DModal
      @title={{i18n this.titleKey}}
      @flash={{this.errorMessage}}
      @closeModal={{@closeModal}}
      class="add-edit-entry-modal"
    >
      <:body>
        <div class="form-horizontal">
          <div class="control-group">
            <label>{{i18n "exige_registry.modal.build_number_label"}}</label>
            <input class="form-control" value={{this.buildNumber}} {{on "input" this.updateBuildNumber}} />
          </div>

          <div class="control-group">
            <label>{{i18n "exige_registry.modal.side_label"}}</label>
            <select class="form-control" value={{this.side}} {{on "change" this.updateSide}} {{didInsert this.setSideSelect}}>
              <option value="">-</option>
              <option value="LHD">LHD</option>
              <option value="RHD">RHD</option>
            </select>
          </div>

          <div class="control-group">
            <label>{{i18n "exige_registry.modal.engine_label"}}</label>
            <select class="form-control" value={{this.engine}} {{on "change" this.updateEngine}} {{didInsert this.setEngineSelect}}>
              <option value="">-</option>
              <option value="VHPD 170">VHPD 170</option>
              <option value="VHPD 190">VHPD 190</option>
              <option value="Honda NA">Honda NA</option>
              <option value="Honda SC">Honda SC</option>
              <option value="Duratec">Duratec</option>
              <option value="Other">Other</option>
            </select>
            {{#if this.isOtherEngine}}
              <p class="reassign-hint">{{i18n "exige_registry.modal.engine_other_hint"}}</p>
            {{/if}}
          </div>

          <div class="control-group">
            <label>{{i18n "exige_registry.modal.colour_label"}}</label>
            <select class="form-control" value={{this.colour}} {{on "change" this.updateColour}} {{didInsert this.setColourSelect}}>
              <option value="">-</option>
              <option value="Chrome Orange">Chrome Orange</option>
              <option value="Deep Purple">Deep Purple</option>
              <option value="Titanium">Titanium</option>
              <option value="Ruby Red">Ruby Red</option>
              <option value="New Aluminium">New Aluminium</option>
              <option value="Lotus Racing Green">Lotus Racing Green</option>
              <option value="Azure Blue">Azure Blue</option>
              <option value="Laser Blue">Laser Blue</option>
              <option value="Nautilus Blue">Nautilus Blue</option>
              <option value="Mustard Yellow">Mustard Yellow</option>
              <option value="Black">Black</option>
              <option value="Monaco White">Monaco White</option>
              <option value="Calypso Red">Calypso Red</option>
            </select>
          </div>

          <div class="control-group">
            <label>{{i18n "exige_registry.modal.notes_label"}}</label>
            <textarea class="form-control" rows="5" {{on "input" this.updateNotes}}>{{this.notes}}</textarea>
          </div>

          {{#if this.isEditing}}
            <div class="control-group reassign-group">
              <label>{{i18n "exige_registry.modal.reassign_label"}}</label>
              <div class="reassign-row">
                <input
                  class="form-control"
                  placeholder={{i18n "exige_registry.modal.reassign_placeholder"}}
                  value={{this.newOwnerUsername}}
                  {{on "input" this.updateNewOwnerUsername}}
                />
                <DButton
                  @translatedLabel={{i18n "exige_registry.modal.reassign_button"}}
                  @action={{this.reassign}}
                  @disabled={{this.isReassigning}}
                  class="btn-default"
                />
              </div>
            </div>
          {{/if}}
        </div>
      </:body>

      <:footer>
        {{#if this.isEditing}}
          <DButton
            @translatedLabel={{i18n "exige_registry.modal.delete_button"}}
            @action={{this.remove}}
            @disabled={{this.isSaving}}
            class="btn-danger"
          />
        {{/if}}
        <DModalCancel @close={{@closeModal}} />
        <DButton
          @translatedLabel={{i18n "exige_registry.modal.save_button"}}
          @action={{this.save}}
          @disabled={{this.isSaving}}
          class="btn-primary"
        />
      </:footer>
    </DModal>
  </template>

  @action
  updateBuildNumber(event) { this.buildNumber = event.target.value; }
  @action
  updateSide(event) { this.side = event.target.value; }
  @action
  updateEngine(event) { this.engine = event.target.value; }
  @action
  updateColour(event) { this.colour = event.target.value; }
  @action
  updateNotes(event) { this.notes = event.target.value; }
  @action
  updateNewOwnerUsername(event) { this.newOwnerUsername = event.target.value; }

  @action
  setSideSelect(element) { element.value = this.side; }
  @action
  setEngineSelect(element) { element.value = this.engine; }
  @action
  setColourSelect(element) { element.value = this.colour; }

  buildPayload() {
    return {
      entry: {
        build_number: this.buildNumber,
        side: this.side || null,
        engine: this.engine || null,
        colour: this.colour || null,
        notes: this.notes,
      },
    };
  }

  @action
  async save() {
    this.isSaving = true;
    this.errorMessage = "";

    try {
      const id = this.args.model?.entry?.id;
      await ajax(id ? `/registry/${id}.json` : "/registry.json", {
        type: id ? "PUT" : "POST",
        data: this.buildPayload(),
      });

      this.args.model?.onSuccess?.();
      this.args.closeModal();
    } catch (error) {
      popupAjaxError(error);
      this.errorMessage = error?.message || "Unable to save this entry.";
    } finally {
      this.isSaving = false;
    }
  }

  @action
  async remove() {
    if (!window.confirm("Are you sure you want to remove this entry from the registry?")) {
      return;
    }

    this.isSaving = true;
    this.errorMessage = "";

    try {
      await ajax(`/registry/${this.args.model.entry.id}.json`, { type: "DELETE" });
      this.args.model?.onSuccess?.();
      this.args.closeModal();
    } catch (error) {
      popupAjaxError(error);
      this.errorMessage = error?.message || "Unable to remove this entry.";
    } finally {
      this.isSaving = false;
    }
  }

  @action
  async reassign() {
    const username = this.newOwnerUsername.trim();
    if (!username) {
      return;
    }

    if (!window.confirm(`Hand this entry over to ${username}?`)) {
      return;
    }

    this.isReassigning = true;
    this.errorMessage = "";

    try {
      await ajax(`/registry/${this.args.model.entry.id}/reassign.json`, {
        type: "PUT",
        data: { username },
      });

      this.args.model?.onSuccess?.();
      this.args.closeModal();
    } catch (error) {
      popupAjaxError(error);
      this.errorMessage = error?.message || "Unable to reassign this entry.";
    } finally {
      this.isReassigning = false;
    }
  }
}
