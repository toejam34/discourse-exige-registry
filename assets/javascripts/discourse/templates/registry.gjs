import { fn } from "@ember/helper";
import { on } from "@ember/modifier";
import DButton from "discourse/components/d-button";
import i18n from "discourse/helpers/i18n";
import { and } from "truth-helpers";

<template>
  <div class="exige-registry-container wrap">
    <div class="exige-registry-header">
      <h1>{{i18n "exige_registry.title"}}</h1>
      <div class="exige-registry-actions">
        {{#if @controller.currentUser}}
          <DButton
            @translatedLabel={{i18n "exige_registry.register_button"}}
            @icon="plus"
            @action={{@controller.openRegisterModal}}
            class="btn-primary"
          />
        {{/if}}
      </div>
    </div>

    <div class="exige-registry-filters">
      <div class="filter-input">
        <input
          type="search"
          value={{@controller.searchValue}}
          placeholder={{i18n "exige_registry.filters.search_placeholder"}}
          {{on "input" @controller.onSearch}}
          class="form-control"
          autocomplete="off"
        />
      </div>

      <select
        class="form-control"
        value={{@controller.side}}
        {{on "change" @controller.onSideChange}}
      >
        <option value="">{{i18n "exige_registry.filters.all_sides"}}</option>
        <option value="LHD">LHD</option>
        <option value="RHD">RHD</option>
      </select>

      <select
        class="form-control"
        value={{@controller.engine}}
        {{on "change" @controller.onEngineChange}}
      >
        <option value="">{{i18n "exige_registry.filters.all_engines"}}</option>
        <option value="VHPD 170">VHPD 170</option>
        <option value="VHPD 190">VHPD 190</option>
        <option value="Honda NA">Honda NA</option>
        <option value="Honda SC">Honda SC</option>
        <option value="Duratec">Duratec</option>
        <option value="Other">Other</option>
      </select>

      <select
        class="form-control"
        value={{@controller.colour}}
        {{on "change" @controller.onColourChange}}
      >
        <option value="">{{i18n "exige_registry.filters.all_colours"}}</option>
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

      <DButton
        @translatedLabel={{i18n "exige_registry.filters.reset"}}
        @icon="sync"
        @action={{@controller.resetFilters}}
        class="btn-default"
      />
    </div>

    <div class="exige-registry-table-wrapper">
      <table class="exige-registry-table">
        <thead>
          <tr>
            <th>{{i18n "exige_registry.columns.owner"}}</th>
            <th class="sortable-col" {{on "click" @controller.toggleSortByBuildNumber}}>
              {{i18n "exige_registry.columns.build_number"}}{{@controller.buildNumberSortIndicator}}
            </th>
            <th>{{i18n "exige_registry.columns.side"}}</th>
            <th>{{i18n "exige_registry.columns.engine"}}</th>
            <th>{{i18n "exige_registry.columns.colour"}}</th>
            <th>{{i18n "exige_registry.columns.notes"}}</th>
            <th>{{i18n "exige_registry.columns.actions"}}</th>
          </tr>
        </thead>
        <tbody>
          {{#each @model.entries as |entry|}}
            <tr>
              <td class="member-col">
                {{#if entry.user_id}}
                  {{#if entry.avatar_url}}
                    <a href="/u/{{entry.username}}">
                      <img src={{entry.avatar_url}} alt="" width="32" height="32" />
                      <span>{{entry.username}}</span>
                    </a>
                  {{else}}
                    <span>{{entry.username}}</span>
                  {{/if}}
                {{else}}
                  <span class="unclaimed-badge">{{i18n "exige_registry.unclaimed"}}</span>
                {{/if}}
              </td>
              <td class="build-col">{{entry.build_number}}</td>
              <td>
                {{#if entry.side}}
                  <span class="side-badge side-badge--{{entry.side}}">{{entry.side}}</span>
                {{/if}}
              </td>
              <td class="engine-col">{{entry.engine}}</td>
              <td class="colour-col">{{entry.colour}}</td>
              <td class="notes-col" title={{entry.notes}}>
                {{entry.notes}}
              </td>
              <td>
                {{#if entry.can_edit}}
                  <DButton
                    @icon="pencil-alt"
                    @title={{i18n "exige_registry.edit_button"}}
                    @action={{fn @controller.openEditModal entry}}
                    class="btn-default btn-small"
                  />
                {{else if entry.claimable}}
                  <DButton
                    @translatedLabel={{i18n "exige_registry.claim_button"}}
                    @icon="hand-paper"
                    @action={{fn @controller.claimEntry entry}}
                    class="btn-default btn-small"
                  />
                {{/if}}
                {{#if (and @controller.currentUser.admin entry.user_id)}}
                  <DButton
                    @icon="undo"
                    @title={{i18n "exige_registry.release_button"}}
                    @action={{fn @controller.releaseEntry entry}}
                    class="btn-default btn-small"
                  />
                {{/if}}
              </td>
            </tr>
          {{else}}
            <tr>
              <td colspan="7" class="exige-registry-empty">
                <p>{{i18n "exige_registry.no_results"}}</p>
              </td>
            </tr>
          {{/each}}
        </tbody>
      </table>
    </div>

    <div class="exige-registry-pagination">
      <DButton
        @icon="chevron-left"
        @action={{@controller.previousPage}}
        @disabled={{@controller.isFirstPage}}
        class="btn-default"
      />

      <span class="page-indicator">
        {{i18n "exige_registry.pagination" current=@controller.page total=@model.meta.total_pages}}
      </span>

      <DButton
        @icon="chevron-right"
        @action={{@controller.nextPage}}
        @disabled={{@controller.isLastPage}}
        class="btn-default"
      />
    </div>
  </div>
</template>
