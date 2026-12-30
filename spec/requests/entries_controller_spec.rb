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

  describe "sorting" do
    def sorted_builds(sort, dir)
      get "/registry.json", params: { sort: sort, dir: dir }
      expect(response.status).to eq(200)
      response.parsed_body["entries"].map { |entry| entry["build_number"] }
    end

    it "orders build numbers by number, not as text" do
      %w[1146 604 037].each { |number| create_entry(build_number: number) }

      expect(sorted_builds("build_number", "asc")).to eq(%w[037 604 1146])
      expect(sorted_builds("build_number", "desc")).to eq(%w[1146 604 037])
    end

    it "lists unclaimed cars after owned ones in both directions" do
      zed = Fabricate(:user, username: "Zed")
      create_entry(build_number: "1", user: nil, username: "Unclaimed")
      create_entry(build_number: "2", user: zed)
      create_entry(build_number: "3")

      expect(sorted_builds("owner", "asc")).to eq(%w[3 2 1])
      expect(sorted_builds("owner", "desc")).to eq(%w[2 3 1])
    end

    it "sorts the other columns with blanks last and ties by build number" do
      create_entry(build_number: "1", side: "", engine: nil, colour: "")
      create_entry(build_number: "20", side: "LHD", engine: "Duratec", colour: "Black")
      create_entry(build_number: "3", side: "RHD", engine: "Other", colour: "Titanium")
      create_entry(build_number: "4", side: "LHD", engine: "Duratec", colour: "Black")

      %w[side engine colour].each do |column|
        expect(sorted_builds(column, "asc")).to eq(%w[4 20 3 1])
        expect(sorted_builds(column, "desc")).to eq(%w[3 4 20 1])
      end
    end

    it "falls back to the latest update for an unknown column" do
      create_entry(build_number: "1", updated_at: 2.days.ago)
      create_entry(build_number: "2", updated_at: 1.day.ago)

      expect(sorted_builds("id; DROP TABLE users", "desc")).to eq(%w[2 1])
    end
  end

  describe "registering a car" do
    fab!(:member) { Fabricate(:user, username: "new_member") }

    def register(attributes)
      post "/registry.json", params: { entry: attributes }
    end

    before { sign_in(member) }

    it "claims the unclaimed entry for that build number and fills it in" do
      entry =
        create_entry(
          user: nil,
          username: "Unclaimed",
          build_number: "079",
          side: "RHD",
          colour: "Black",
        )

      expect {
        register(build_number: "079", side: "", engine: "Other", notes: "Track car")
      }.not_to change { ExigeRegistry::ExigeRegistryEntry.count }

      expect(response.status).to eq(200)
      expect(entry.reload).to have_attributes(
        user_id: member.id,
        username: "new_member",
        side: "RHD",
        colour: "Black",
        engine: "Other",
        notes: "Track car",
      )
    end

    it "keeps notes already on the unclaimed entry" do
      entry = create_entry(user: nil, username: "Unclaimed", notes: "Black Audi UK RHD")

      register(build_number: "514", notes: "21k miles")

      expect(entry.reload.notes).to eq("21k miles\nBlack Audi UK RHD")
    end

    it "recognises the build number however it is typed" do
      entry = create_entry(user: nil, username: "Unclaimed", build_number: "079")

      register(build_number: " 79 ")

      expect(entry.reload).to have_attributes(user_id: member.id, build_number: "079")
    end

    it "leaves the unclaimed entry alone when the details are not valid" do
      entry = create_entry(user: nil, username: "Unclaimed")

      register(build_number: "514", engine: "Steam")

      expect(response.status).to eq(422)
      expect(entry.reload.user_id).to be_nil
    end

    it "does not register the same car to the same member twice" do
      create_entry(user: member)

      expect { register(build_number: "514") }.not_to change {
        ExigeRegistry::ExigeRegistryEntry.count
      }

      expect(response.status).to eq(422)
      expect(response.parsed_body["errors"].first).to include("514")
    end

    it "still adds a new entry when nobody has listed the build number" do
      create_entry(user: nil, username: "Unclaimed", build_number: "100")

      expect { register(build_number: "10") }.to change {
        ExigeRegistry::ExigeRegistryEntry.count
      }.by(1)
    end

    it "does not match entries that have no build number" do
      entry = create_entry(user: nil, username: "Unclaimed", build_number: "")

      register(build_number: "", notes: "Unknown build")

      expect(entry.reload.user_id).to be_nil
    end
  end
end
