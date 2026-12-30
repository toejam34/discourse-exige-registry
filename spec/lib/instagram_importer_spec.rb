# frozen_string_literal: true

RSpec.describe ExigeRegistry::Instagram::Importer do
  fab!(:category)

  let(:token) { "EAAtoken" }
  let(:accounts_url) { "https://graph.facebook.com/me/assigned_instagram_accounts" }
  let(:media_url) { "https://graph.facebook.com/178/media" }
  let(:accounts) { [{ id: "9", username: "other" }, { id: "178", username: "exigesdotcom" }] }
  let(:topic) do
    Topic.find_by(id: PluginStore.get(ExigeRegistry::PLUGIN_NAME, "instagram_topic_id"))
  end

  before do
    SiteSetting.exige_registry_enabled = true
    SiteSetting.exige_instagram_enabled = true
    SiteSetting.exige_instagram_access_token = token
    SiteSetting.exige_instagram_category = category.id.to_s
    SiteSetting.exige_instagram_first_posts = 2
    stub_json(accounts_url, { data: accounts })
  end

  def stub_json(url, body, status: 200)
    stub_request(:get, url).with(query: hash_including({})).to_return(
      status: status,
      body: body.to_json,
    )
  end

  def item(day)
    {
      id: day.to_s,
      permalink: "https://www.instagram.com/p/post#{day}/",
      timestamp: "2026-12-#{day}T10:00:00+0000",
    }
  end

  def stub_media(*items)
    stub_json(media_url, { data: items })
  end

  def run
    described_class.new.run
  end

  def shown
    topic.posts.where("post_number > 1").order(:post_number).map { |post| post.raw[/post\d+/] }
  end

  def admin_messages
    Topic.private_messages.where(title: I18n.t("exige_instagram.problem_title"))
  end

  it "makes the topic with the most recent posts, oldest first" do
    stub_media(item(13), item(12), item(11))
    run

    expect(topic.category).to eq(category)
    expect(topic.first_post.cooked).to include("https://www.instagram.com/exigesdotcom/")
    expect(shown).to eq(%w[post12 post13])
    wrap = Nokogiri::HTML5.fragment(topic.posts.last.cooked).at_css("[data-wrap='instagram-post']")
    expect(wrap.at_css("a")["href"]).to eq("https://www.instagram.com/p/post13/")
  end

  it "adds only new posts afterwards, and leaves deleted ones deleted" do
    stub_media(item(12))
    run
    PostDestroyer.new(Discourse.system_user, topic.posts.last, context: "spec").destroy

    stub_media(item(15), item(14), item(13), item(12))
    2.times { run }

    expect(shown).to eq(%w[post13 post14 post15])
  end

  it "ignores addresses that are not Instagram posts" do
    stub_media(item(12).merge(permalink: "https://example.com/p/post12/"), item(11))
    run
    expect(shown).to eq(%w[post11])
  end

  it "does nothing while it is turned off" do
    SiteSetting.exige_instagram_enabled = false
    run
    expect(a_request(:get, accounts_url).with(query: hash_including({}))).not_to have_been_made
  end

  describe "problems" do
    let(:expired) { { error: { code: 190, message: "Token expired" } } }

    it "tells admins once, until it has worked again" do
      stub_json(media_url, expired, status: 400)
      2.times { run }
      expect(admin_messages.count).to eq(1)
      expect(admin_messages.first.first_post.raw).to include("Token expired")

      stub_media(item(11))
      run
      stub_json(media_url, expired, status: 400)
      run
      expect(admin_messages.count).to eq(2)
    end

    it "stays quiet about temporary failures, and keeps the token out of the log" do
      logger =
        track_log_messages do
          stub_json(media_url, { error: { code: 4, message: "Slow down" } }, status: 400)
          run
          stub_request(:get, media_url).with(query: hash_including({})).to_timeout
          run
        end

      expect(admin_messages.count).to eq(0)
      expect(logger.warnings.join).to include("Slow down").and exclude_token
    end

    it "never shows posts from another account" do
      SiteSetting.exige_instagram_username = "someone_else"
      stub_media(item(11))
      run
      expect(topic).to be_nil
      expect(admin_messages.first.first_post.raw).to include("someone_else")
    end

    it "asks for a category when none is chosen" do
      SiteSetting.exige_instagram_category = ""
      run
      expect(admin_messages.first.first_post.raw).to include("category")
    end
  end

  def exclude_token
    satisfy("not include the token") { |text| text.exclude?(token) }
  end

  describe "with an Instagram Login token" do
    let(:token) { "IGAAold" }
    let(:refresh_url) { "https://graph.instagram.com/refresh_access_token" }

    before do
      stub_json("https://graph.instagram.com/me", { user_id: "178", username: "exigesdotcom" })
      stub_json("https://graph.instagram.com/178/media", { data: [item(11)] })
      stub_json(refresh_url, { access_token: "IGAAnew", expires_in: 5_183_944 })
    end

    it "reads the account and renews the token weekly" do
      freeze_time
      run
      expect(shown).to eq(%w[post11])
      expect(SiteSetting.exige_instagram_access_token).to eq("IGAAold")

      freeze_time 8.days.from_now
      2.times { run }
      expect(SiteSetting.exige_instagram_access_token).to eq("IGAAnew")
      expect(a_request(:get, refresh_url).with(query: hash_including({}))).to have_been_made.once
    end
  end
end
