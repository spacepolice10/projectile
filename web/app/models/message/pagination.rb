module Message::Pagination
  extend ActiveSupport::Concern

  PAGE_SIZE = 40

  included do
    scope :ordered, -> { order(:created_at, :id) }

    scope :last_page, -> { last_page_of(PAGE_SIZE) }
    scope :first_page, -> { ordered.first(PAGE_SIZE) }

    scope :before, ->(message) {
      where(
        "messages.created_at < :created_at OR (messages.created_at = :created_at AND messages.id < :id)",
        created_at: message.created_at,
        id: message.id
      )
    }
    scope :after, ->(message) {
      where(
        "messages.created_at > :created_at OR (messages.created_at = :created_at AND messages.id > :id)",
        created_at: message.created_at,
        id: message.id
      )
    }

    scope :page_before, ->(message) { before(message).last_page }
    scope :page_after, ->(message) { after(message).first_page }
  end

  class_methods do
    def last_page_of(size)
      ordered.last(size)
    end

    def page_around(message)
      page_before(message) + [ message ] + page_after(message)
    end

    def paged?
      offset(PAGE_SIZE).exists?
    end
  end
end
