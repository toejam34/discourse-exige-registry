# frozen_string_literal: true

module ExigeRegistry
  module Instagram
    # Something an admin has to fix. `key` identifies the kind of problem, so
    # that admins are told about each one once.
    class Problem < StandardError
      attr_reader :key

      def initialize(key, message)
        @key = key.to_s
        super(message)
      end
    end

    # A failure that is expected to clear by itself, such as a rate limit.
    class TemporaryError < StandardError
    end

    # Reads the forum's own Instagram account.
    #
    # Meta issues two kinds of token, each with its own host:
    # - Instagram Login tokens ("IG..."), which last 60 days and can be refreshed
    # - Unified Login / system user tokens, which can be set never to expire
    class Client
      INSTAGRAM_HOST = "graph.instagram.com"
      FACEBOOK_HOST = "graph.facebook.com"
      MEDIA_FIELDS = "id,permalink,timestamp"
      MEDIA_LIMIT = 25
      TEMPORARY_CODES = [1, 2, 4, 17, 32, 613].freeze

      def initialize(token)
        @token = token.to_s.strip
      end

      def refreshable?
        @token.start_with?("IG")
      end

      def recent_media(username)
        get("#{account_id(username)}/media", fields: MEDIA_FIELDS, limit: MEDIA_LIMIT)["data"] || []
      end

      def refresh_token
        get("refresh_access_token", grant_type: "ig_refresh_token")["access_token"].presence ||
          raise(TemporaryError, "Instagram did not return a new token")
      end

      private

      def account_id(username)
        accounts =
          if refreshable?
            [get("me", fields: "user_id,username")]
          else
            get("me/assigned_instagram_accounts", fields: "id,username", limit: 100)["data"] || []
          end

        wanted = username.delete_prefix("@")
        account = accounts.find { |candidate| candidate["username"].to_s.casecmp?(wanted) }

        if account.nil?
          raise Problem.new(:account, I18n.t("exige_instagram.problems.account", username: wanted))
        end

        account["user_id"] || account["id"]
      end

      # The token is part of the address, so messages here never include the address.
      def get(path, params)
        query = params.merge(access_token: @token).to_query
        response =
          FinalDestination::HTTP.start(
            refreshable? ? INSTAGRAM_HOST : FACEBOOK_HOST,
            443,
            use_ssl: true,
            open_timeout: 5,
            read_timeout: 15,
          ) { |http| http.get("/#{path}?#{query}") }

        body = JSON.parse(response.body)
        return body if response.code == "200"

        raise_api_error(response.code.to_i, body["error"] || {})
      rescue JSON::ParserError,
             SocketError,
             SystemCallError,
             Timeout::Error,
             OpenSSL::SSL::SSLError => e
        raise TemporaryError, "Instagram can't be reached (#{e.class})"
      end

      def raise_api_error(status, error)
        message = error["message"].presence || "HTTP #{status}"

        if status == 429 || status >= 500 || error["is_transient"] ||
             TEMPORARY_CODES.include?(error["code"])
          raise TemporaryError, message
        end

        raise Problem.new(
                "api_#{error["code"] || status}",
                I18n.t("exige_instagram.problems.api", message: message),
              )
      end
    end
  end
end
