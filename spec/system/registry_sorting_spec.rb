# frozen_string_literal: true

RSpec.describe "Sorting the registry" do
  fab!(:user)

  before do
    SiteSetting.exige_registry_enabled = true
    [["2", "Titanium"], ["10", "Black"], ["1", nil]].each do |number, colour|
      ExigeRegistry::ExigeRegistryEntry.create!(
        user: user,
        username: user.username,
        build_number: number,
        colour: colour,
      )
    end
  end

  def expect_builds(*numbers)
    numbers.each_with_index do |number, index|
      expect(page).to have_css(
        ".exige-registry-table tbody tr:nth-child(#{index + 1}) .build-col",
        exact_text: number,
      )
    end
  end

  it "sorts by a column when its heading is clicked, and reverses on a second click" do
    visit "/registry"

    find("th[data-sort='colour']").click
    expect_builds("10", "2", "1")
    expect(page).to have_css("th[data-sort='colour'][aria-sort='ascending']", text: "▲")

    find("th[data-sort='colour']").click
    expect_builds("2", "10", "1")
    expect(page).to have_css("th[data-sort='colour'][aria-sort='descending']", text: "▼")

    find("th[data-sort='build_number']").click
    expect_builds("1", "2", "10")
    expect(page).to have_css("th[data-sort='colour'][aria-sort='none']")
  end
end
