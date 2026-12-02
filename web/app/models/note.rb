class Note < ApplicationRecord
  include Recordable

  has_rich_text :body

  include Recordable::ActivityTracking

  def name
    body_lines.first.presence || "Untitled note"
  end

  def excerpt
    body_lines.drop(1).join(" ").presence
  end

  private
    def body_lines
      body.to_plain_text.lines.map(&:strip).reject(&:blank?)
    end
end
