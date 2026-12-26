# frozen_string_literal: true

RSpec.describe ExigeRegistry::ExigeRegistryEntry do
  fab!(:user)

  before { SiteSetting.exige_registry_enabled = true }

  def build_entry(attributes = {})
    described_class.new(
      { user: user, username: user.username, build_number: "1" }.merge(attributes),
    )
  end

  it "accepts the default options" do
    expect(build_entry(engine: "Duratec", colour: "Black")).to be_valid
  end

  it "accepts options added in the site settings and rejects unknown ones" do
    expect(build_entry(engine: "K20 Turbo")).not_to be_valid
    expect(build_entry(colour: "Midnight Black")).not_to be_valid

    SiteSetting.exige_registry_engine_options += "|K20 Turbo"
    SiteSetting.exige_registry_colour_options += "|Midnight Black"

    expect(build_entry(engine: "K20 Turbo", colour: "Midnight Black")).to be_valid
  end

  it "keeps a removed option on entries that already use it" do
    entry = build_entry(engine: "Duratec", colour: "Titanium")
    entry.save!

    SiteSetting.exige_registry_engine_options = "Honda NA|Other"
    SiteSetting.exige_registry_colour_options = "Black"

    expect(entry.reload.update(engine: "Duratec", colour: "Titanium", notes: "New")).to eq(true)
    expect(entry.update(engine: "Honda SC")).to eq(false)
    expect(build_entry(engine: "Duratec")).not_to be_valid
  end

  it "prefers the most specific colour named in the notes" do
    SiteSetting.exige_registry_colour_options = "Black|Midnight Black"

    specific = build_entry(notes: "Painted midnight black")
    specific.save!
    plain = build_entry(notes: "Black, one owner")
    plain.save!

    expect(specific.colour).to eq("Midnight Black")
    expect(plain.colour).to eq("Black")
  end
end
