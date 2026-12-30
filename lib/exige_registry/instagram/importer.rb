# frozen_string_literal: true

module ExigeRegistry
  module Instagram
    # Adds the forum's new Instagram posts to one topic, oldest first. Each is a
    # link that the browser turns into Instagram's own embed, so nothing is copied.
    class Importer
      REFRESH_EVERY = 7.days
      PERMALINK = %r{\Ahttps://www\.instagram\.com/(?:[\w.]+/)?(?:p|reel|tv)/[\w-]+/?\z}

      def run
        return if !SiteSetting.exige_registry_enabled || !SiteSetting.exige_instagram_enabled

        import
        store.remove("instagram_problem")
      rescue TemporaryError => e
        log(e.message)
      rescue Problem => e
        log(e.message)
        tell_admins(e)
      end

      private

      def import
        if SiteSetting.exige_instagram_access_token.blank?
          raise Problem.new(:token, I18n.t("exige_instagram.problems.token"))
        end
        if !Category.exists?(id: SiteSetting.exige_instagram_category.to_i)
          raise Problem.new(:category, I18n.t("exige_instagram.problems.category"))
        end

        refresh_token_if_due

        media =
          Client.new(SiteSetting.exige_instagram_access_token).recent_media(
            SiteSetting.exige_instagram_username,
          )
        new_items(media).each { |item| add_post(item) }
      end

      def new_items(media)
        items =
          media.select { |item| item["permalink"]&.match?(PERMALINK) }.sort_by { published_at(_1) }
        last = store.get("instagram_last_posted_at")
        return items.last(SiteSetting.exige_instagram_first_posts) if last.blank?

        items.select { |item| published_at(item) > Time.zone.parse(last) }
      end

      def published_at(item)
        Time.zone.parse(item["timestamp"])
      end

      def add_post(item)
        link = I18n.t("exige_instagram.link")
        PostCreator.create!(
          Discourse.system_user,
          topic_id: topic.id,
          raw: "[wrap=instagram-post]\n[#{link}](#{item["permalink"]})\n[/wrap]",
          skip_validations: true,
        )
        store.set("instagram_last_posted_at", published_at(item).iso8601)
      end

      # Made with the first post. An admin can move or rename it.
      def topic
        existing = Topic.find_by(id: store.get("instagram_topic_id"))
        return existing if existing

        username = SiteSetting.exige_instagram_username.delete_prefix("@")
        post =
          PostCreator.create!(
            Discourse.system_user,
            title: I18n.t("exige_instagram.topic_title", site: SiteSetting.title),
            raw:
              I18n.t("exige_instagram.topic_intro", url: "https://www.instagram.com/#{username}/"),
            category: SiteSetting.exige_instagram_category.to_i,
            skip_validations: true,
          )
        store.set("instagram_topic_id", post.topic_id)
        post.topic
      end

      # Instagram Login tokens stop working after 60 days unless refreshed.
      def refresh_token_if_due
        token = SiteSetting.exige_instagram_access_token
        client = Client.new(token)
        return if !client.refreshable?

        state = store.get("instagram_token") || {}
        if state["digest"] != digest(token)
          remember_token(token)
        elsif Time.zone.parse(state["since"]) < REFRESH_EVERY.ago
          new_token = client.refresh_token
          SiteSetting.exige_instagram_access_token = new_token
          remember_token(new_token)
        end
      end

      def remember_token(token)
        store.set("instagram_token", { digest: digest(token), since: Time.zone.now.iso8601 })
      end

      def digest(token)
        Digest::SHA256.hexdigest(token)
      end

      # Once for each kind of problem, until the feed has worked again.
      def tell_admins(problem)
        return if store.get("instagram_problem") == problem.key

        PostCreator.create!(
          Discourse.system_user,
          archetype: Archetype.private_message,
          target_group_names: Group[:admins].name,
          title: I18n.t("exige_instagram.problem_title"),
          raw:
            I18n.t(
              "exige_instagram.problem_body",
              problem: problem.message,
              base_url: Discourse.base_url,
            ),
          skip_validations: true,
        )
        store.set("instagram_problem", problem.key)
      end

      def store
        @store ||= PluginStore.new(PLUGIN_NAME)
      end

      def log(message)
        Rails.logger.warn("Exige Instagram feed: #{message}")
      end
    end
  end
end
