class Message < ApplicationRecord
  include Pagination

  belongs_to :discussable, polymorphic: true
  belongs_to :user

  has_rich_text :body
  include Mentionable
  include Notifiable

  validates :body, presence: true

  after_create_commit :broadcast_message_created
  after_update_commit :broadcast_message_updated
  after_destroy_commit :broadcast_message_removed

  private
    def broadcast_message_created
      broadcast_append_to discussable, target: "messages", partial: "projects/messages/message", locals: { message: self, viewer: nil }
      broadcast_remove_to discussable, target: "messages-empty"
    end

    def broadcast_message_updated
      broadcast_replace_to discussable, target: self, partial: "projects/messages/message", locals: { message: self, viewer: nil }, attributes: { maintain_scroll: true }
    end

    def broadcast_message_removed
      broadcast_remove_to discussable, target: self
    end
end
