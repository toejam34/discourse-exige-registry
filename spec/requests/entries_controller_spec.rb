# frozen_string_literal: true

RSpec.describe ExigeRegistry::EntriesController do
  fab!(:owner) { Fabricate(:user, username: "exige_owner") }

  let(:googlebot) { "Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)" }

  before { SiteSetting.exige_registry_enabled = true }

  def create_entry(attributes = {})
    ExigeRegistry::ExigeRegistryEntry.create!(
      { user: owner, username: "exige_owner", build_number: "514" }.merge(attributes),
    )
  end

  def get_as_crawler(path = "/registry", params: {})
    get path, params: params, headers: { "HTTP_USER_AGENT" => googlebot }
    expect(response.status).to eq(200)
    Nokogiri.HTML5(response.body)
  end

  def build_numbers(page)
    page.css(".exige-registry-table tbody tr td:nth-child(2)").map { |cell| cell.text.strip }
  end

  describe "the page search engines read" do
    it "lists the details of each car" do
      create_entry(side: "RHD", engine: "VHPD 190", colour: "Laser Blue", notes: "UK car")

      cells = get_as_crawler.css(".exige-registry-table tbody td").map { |cell| cell.text.strip }

      expect(cells).to eq(["exige_owner", "514", "RHD", "VHPD 190", "Laser Blue", "UK car"])
    end

    it "shows a car without an owner as unclaimed" do
      create_entry(user: nil, username: "imported_name")

      page = get_as_crawler

      expect(page.at_css(".exige-registry-table tbody td").text.strip).to eq("Unclaimed")
      expect(response.body).not_to include("imported_name")
    end

    it "escapes what members type" do
      create_entry(notes: "<script>alert(1)</script>")

      expect(get_as_crawler.css(".exige-registry-table script")).to be_empty
      expect(response.body).to include("&lt;script&gt;alert(1)&lt;/script&gt;")
    end

    it "has its own title and description" do
      SiteSetting.title = "Exiges.com"
      SiteSetting.exige_registry_title = "Exige Registry"
      create_entry

      page = get_as_crawler

      expect(page.title).to eq("Exige Registry - Exiges.com")
      expect(page.at_css("h1").text).to eq("Exige Registry")
      expect(page.at_css("meta[name=description]")["content"]).to include("build number")
    end

    it "links pages together and gives each its own address" do
      55.times { |i| create_entry(build_number: (100 + i).to_s, updated_at: i.minutes.ago) }

      first = get_as_crawler
      expect(build_numbers(first)).to eq((100..149).map(&:to_s))
      expect(first.at_css("link[rel=canonical]")["href"]).to end_with("/registry")
      expect(first.at_css("a[rel=next]")["href"]).to eq("/registry?page=2")
      expect(first.at_css("a[rel=prev]")).to be_nil

      second = get_as_crawler("/registry?page=2")
      expect(build_numbers(second)).to eq((150..154).map(&:to_s))
      expect(second.at_css("link[rel=canonical]")["href"]).to end_with("/registry?page=2")
      expect(second.title).to include("2")
      expect(second.at_css("a[rel=prev]")["href"]).to eq("/registry")
      expect(second.at_css("a[rel=next]")).to be_nil
    end

    it "treats filtered and out-of-range addresses as the page they duplicate" do
      create_entry(side: "RHD")

      page = get_as_crawler(params: { side: "LHD", q: "nothing", page: "99" })

      expect(build_numbers(page)).to eq(["514"])
      expect(page.at_css("link[rel=canonical]")["href"]).to end_with("/registry")
    end

    it "copes with a malformed page number" do
      create_entry

      expect(build_numbers(get_as_crawler("/registry?page[]=2"))).to eq(["514"])
    end

    it "is not shown when the forum requires login" do
      SiteSetting.login_required = true
      create_entry(notes: "Private note")

      get "/registry", headers: { "HTTP_USER_AGENT" => googlebot }

      expect(response.body).not_to include("Private note")
    end
  end

  describe "the JSON the registry page uses" do
    it "does not repeat or miss cars that were updated at the same moment" do
      now = Time.zone.now
      25.times { |i| create_entry(build_number: i.to_s, updated_at: now) }

      ids =
        (1..3).flat_map do |page|
          get "/registry.json", params: { page: page, per_page: 10 }
          response.parsed_body["entries"].map { |entry| entry["id"] }
        end

      expect(ids).to eq(ExigeRegistry::ExigeRegistryEntry.order(id: :desc).pluck(:id))
    end

    it "still applies filters" do
      create_entry(side: "RHD")
      create_entry(build_number: "334", side: "LHD")

      get "/registry.json", params: { side: "LHD" }

      expect(response.parsed_body["entries"].map { |entry| entry["build_number"] }).to eq(["334"])
    end
  end
end
