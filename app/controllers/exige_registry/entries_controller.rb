# frozen_string_literal: true

module ::ExigeRegistry
  class EntriesController < ::ApplicationController
    requires_plugin ::ExigeRegistry::PLUGIN_NAME

    skip_before_action :check_xhr, only: :index
    before_action :ensure_registry_enabled
    before_action :ensure_logged_in, only: %i[create update destroy claim reassign release]
    before_action :ensure_user_can_add, only: :create

    def index
      respond_to do |format|
        format.html { render "default/empty" }
        format.json do
          entries = ::ExigeRegistry::ExigeRegistryEntry.includes(:user)
          entries = apply_filters(entries)

          total_count = entries.count
          per_page = (params[:per_page].presence || 50).to_i.clamp(10, 100)
          total_pages = [(total_count.to_f / per_page).ceil, 1].max
          page = [params[:page].to_i, 1].max
          page = total_pages if page > total_pages

          entries = entries.order(sort_clause)
                            .offset((page - 1) * per_page)
                            .limit(per_page)

          render json: {
            entries: serialize_data(entries, ::ExigeRegistry::ExigeRegistryEntrySerializer),
            meta: {
              total: total_count,
              total_pages: total_pages,
              page: page,
              per_page: per_page,
            },
          }
        end
      end
    end

    def create
      entry = ::ExigeRegistry::ExigeRegistryEntry.new(entry_params)
      entry.user = current_user
      entry.username = current_user.username

      if entry.save
        render_serialized(entry, ::ExigeRegistry::ExigeRegistryEntrySerializer)
      else
        render_json_error(entry)
      end
    end

    def update
      entry = ::ExigeRegistry::ExigeRegistryEntry.find(params[:id])
      raise Discourse::InvalidAccess unless can_edit?(entry)

      if entry.update(entry_params)
        render_serialized(entry, ::ExigeRegistry::ExigeRegistryEntrySerializer)
      else
        render_json_error(entry)
      end
    end

    def destroy
      entry = ::ExigeRegistry::ExigeRegistryEntry.find(params[:id])
      raise Discourse::InvalidAccess unless can_edit?(entry)

      entry.destroy!
      render json: success_json
    end

    def claim
      entry = ::ExigeRegistry::ExigeRegistryEntry.find(params[:id])
      raise Discourse::InvalidAccess if entry.user_id.present?

      entry.user = current_user
      entry.username = current_user.username

      if entry.save
        render_serialized(entry, ::ExigeRegistry::ExigeRegistryEntrySerializer)
      else
        render_json_error(entry)
      end
    end

    # Hands an entry to a different forum member. Allowed for the current
    # owner (handing the car off to its new owner) or an admin.
    def reassign
      entry = ::ExigeRegistry::ExigeRegistryEntry.find(params[:id])
      raise Discourse::InvalidAccess unless can_edit?(entry)

      target_username = params.require(:username).to_s.strip
      target_user = ::User.find_by(username_lower: target_username.downcase)
      raise Discourse::NotFound unless target_user

      entry.user = target_user
      entry.username = target_user.username

      if entry.save
        render_serialized(entry, ::ExigeRegistry::ExigeRegistryEntrySerializer)
      else
        render_json_error(entry)
      end
    end

    # Admin-only: reset an entry back to Unclaimed so anyone can claim it.
    def release
      raise Discourse::InvalidAccess unless current_user.admin?

      entry = ::ExigeRegistry::ExigeRegistryEntry.find(params[:id])
      entry.user = nil
      entry.username = "Unclaimed"

      if entry.save
        render_serialized(entry, ::ExigeRegistry::ExigeRegistryEntrySerializer)
      else
        render_json_error(entry)
      end
    end

    private

    def ensure_registry_enabled
      raise Discourse::NotFound unless SiteSetting.exige_registry_enabled
    end

    def ensure_user_can_add
      return if SiteSetting.exige_registry_allow_all_users_to_add || current_user.admin?

      raise Discourse::InvalidAccess
    end

    def can_edit?(entry)
      current_user.admin? || entry.user_id == current_user.id
    end

    SORTABLE_COLUMNS = %w[build_number updated_at].freeze

    def sort_clause
      column = SORTABLE_COLUMNS.include?(params[:sort]) ? params[:sort] : "updated_at"
      direction = params[:dir] == "asc" ? :asc : :desc
      { column => direction }
    end

    def apply_filters(relation)
      if params[:side].present? && params[:side] != "ALL"
        relation = relation.where(side: params[:side])
      end

      if params[:engine].present?
        relation = relation.where(engine: params[:engine])
      end

      if params[:colour].present?
        relation = relation.where(colour: params[:colour])
      end

      if params[:q].present?
        query = "%#{::ActiveRecord::Base.sanitize_sql_like(params[:q].to_s.downcase)}%"
        relation = relation.where(
          "LOWER(username) LIKE :q OR LOWER(build_number) LIKE :q OR LOWER(notes) LIKE :q",
          q: query,
        )
      end

      relation
    end

    def entry_params
      params.require(:entry).permit(:build_number, :side, :engine, :colour, :notes)
    end
  end
end
