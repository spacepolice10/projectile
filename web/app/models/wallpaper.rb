class Wallpaper
  Entry = Data.define(:id, :name, :photographer, :photographer_url, :photo_url) do
    def image = "wallpapers/#{id}.webp"
    def thumbnail = "wallpapers/#{id}-thumb.webp"
  end

  CATALOG = [
    Entry.new(
      id: "cutting-mat",
      name: "Cutting mat",
      photographer: "Claudio Guglieri",
      photographer_url: "https://unsplash.com/@claudioguglieri",
      photo_url: "https://unsplash.com/photos/dark-blue-abstract-background-with-grid-lines-gb37v81_Ni4"
    ),
    Entry.new(
      id: "spalted-wood",
      name: "Spalted wood",
      photographer: "Marina Reich",
      photographer_url: "https://unsplash.com/@marinareich",
      photo_url: "https://unsplash.com/photos/brown-and-black-wooden-surface-HYZLZYJfkIk"
    )
  ].freeze
  DEFAULT_ID = "cutting-mat"
  IDS = CATALOG.map(&:id).freeze

  class << self
    def all = CATALOG
    def ids = IDS
    def default = find(DEFAULT_ID)
    def find(id) = CATALOG.find { |wallpaper| wallpaper.id == id.to_s }
    def resolve(id) = find(id) || default
    def exist?(id) = IDS.include?(id.to_s)
  end
end
