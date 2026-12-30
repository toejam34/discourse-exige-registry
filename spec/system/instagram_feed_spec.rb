# frozen_string_literal: true

describe "Instagram feed" do
  fab!(:topic)
  fab!(:post) do
    Fabricate(
      :post,
      topic: topic,
      raw:
        "[wrap=instagram-post]\n[See this post on Instagram](https://www.instagram.com/p/Ab1/)\n[/wrap]",
    )
  end

  before { SiteSetting.exige_registry_enabled = true }

  it "shows a post through Instagram, with its caption" do
    visit(topic.relative_url)

    expect(page).to have_css(
      "iframe.instagram-post-embed[src='https://www.instagram.com/p/Ab1/embed/captioned/']",
    )
    expect(page).to have_link("See this post on Instagram")
  end
end
