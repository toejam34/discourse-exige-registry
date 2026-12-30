# frozen_string_literal: true

module ::ExigeRegistry
  class EntriesController < ::ApplicationController
    requires_plugin ::ExigeRegistry::PLUGIN_NAME

    skip_before_action :check_xhr, only: :index
    before_action :ensure_registry_enabled
    before_action :ensure_logged_in, only: %i[create update destroy claim reassign release]
    before_action :ensure_user_can_add, only: :create

    DEFAULT_PER_PAGE = 50

    def index
      respond_to do |format|
        format.html { use_crawler_layout? ? render_crawler_page : render("default/empty") }
        format.json do
          entries = apply_filters(::ExigeRegistry::ExigeRegistryEntry.all)
          per_page = (params[:per_page].presence || DEFAULT_PER_PAGE).to_i.clamp(10, 100)
          entries, meta = paginate(entries, sort_clause, per_page)

          render json: {
                   entries: serialize_data(entries, ::ExigeRegistry::ExigeRegistryEntrySerializer),
                   meta: meta,
                 }
        end
      end
    end

    # A car that is already listed without an owner is claimed rather than added
    # a second time.
    def create
      attributes = entry_params
      same_car = ::ExigeRegistry::ExigeRegistryEntry.with_build_number(attributes[:build_number])

      if same_car.exists?(user_id: current_user.id)
        return(
          render_json_error(
            I18n.t("exige_registry.already_yours", build_number: attributes[:build_number].strip),
          )
        )
      end

      entry = same_car.where(user_id: nil).order(:id).first
      if entry
        entry.fill_in(attributes.except(:build_number))
      else
        entry = ::ExigeRegistry::ExigeRegistryEntry.new(attributes)
      end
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

    # The plain page search engines get instead of the Ember app. It has the same
    # cars per page, in the same order, as the registry's default view, so a
    # search result leads to the page the car is on. Filters are ignored and the
    # canonical URL leaves them out, so filtered links don't count as extra pages.
    def render_crawler_page
      @entries, @meta =
        paginate(
          ::ExigeRegistry::ExigeRegistryEntry.all,
          { "updated_at" => :desc },
          DEFAULT_PER_PAGE,
        )
      @title = SiteSetting.exige_registry_title
      page_title = @title
      page_title += " - #{I18n.t("exige_registry.page", page: @meta[:page])}" if @meta[:page] > 1
      @page_title = "#{page_title} - #{SiteSetting.title}"
      @description_meta = I18n.t("exige_registry.description", total: @meta[:total])
      canonical_url("#{Discourse.base_url}#{registry_page_path(@meta[:page])}")

      render :index
    end

    def registry_page_path(page)
      page > 1 ? "/registry?page=#{page}" : "/registry"
    end
    helper_method :registry_page_path

    def paginate(entries, order, per_page)
      total_count = entries.count
      total_pages = [(total_count.to_f / per_page).ceil, 1].max
      page = params[:page].to_s.to_i.clamp(1, total_pages)

      # The id settles ties, so that no car is repeated or missed between pages.
      entries =
        entries
          .includes(:user)
          .order(order)
          .order(id: :desc)
          .offset((page - 1) * per_page)
          .limit(per_page)

      [entries, { total: total_count, total_pages: total_pages, page: page, per_page: per_page }]
    end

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

    # Build numbers are text, so sort them by their digits: 1146 comes after 604.
    BUILD_NUMBER_ORDER = "NULLIF(REGEXP_REPLACE(build_number, '[^0-9]', '', 'g'), '')::numeric"

    SORT_EXPRESSIONS = {
      "owner" => "CASE WHEN user_id IS NOT NULL THEN LOWER(username) END",
      "build_number" => BUILD_NUMBER_ORDER,
      "side" => "NULLIF(side, '')",
      "engine" => "LOWER(NULLIF(engine, ''))",
      "colour" => "LOWER(NULLIF(colour, ''))",
    }.freeze

    # Cars missing the sorted detail (or an owner) go last in both directions, and
    # cars that share it are listed by build number.
    def sort_clause
      direction = params[:dir] == "asc" ? "ASC" : "DESC"
      expression = SORT_EXPRESSIONS[params[:sort]]
      return { "updated_at" => direction.downcase.to_sym } unless expression

      Arel.sql("#{expression} #{direction} NULLS LAST, #{BUILD_NUMBER_ORDER} ASC NULLS LAST")
    end

    def apply_filters(relation)
      if params[:side].present? && params[:side] != "ALL"
        relation = relation.where(side: params[:side])
      end

      relation = relation.where(engine: params[:engine]) if params[:engine].present?

      relation = relation.where(colour: params[:colour]) if params[:colour].present?

      if params[:q].present?
        query = "%#{::ActiveRecord::Base.sanitize_sql_like(params[:q].to_s.downcase)}%"
        relation =
          relation.where(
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
