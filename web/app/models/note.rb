class Note < ApplicationRecord
  include Recordable
  include Listable

  has_rich_text :body

  def name
    body_strips.first.presence || "Untitled note"
  end

  def excerpt
    body_strips.drop(1).join(" ").presence
  end

  private
    def body_strips
      body.to_plain_text.lines.map(&:strip).reject(&:blank?)
    end
end
