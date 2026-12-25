class Notification < ApplicationRecord
  include Notification::Pushable

  belongs_to :user
  belongs_to :creator, class_name: "User"
  belongs_to :project
  belongs_to :source, polymorphic: true

  scope :unread, -> { where(read_at: nil) }
  scope :read, -> { where.not(read_at: nil) }
  scope :visible_to, ->(user) { where(user: user, project_id: Project.joined_by(user).select(:id)) }
  scope :reverse_chronologically, -> { order(created_at: :desc, id: :desc) }
  scope :ordered_by_read, -> { order(read_at: :desc, created_at: :desc, id: :desc) }
  scope :preloaded, -> { preload(:project, :source, creator: :avatar_attachment) }

  after_create_commit :broadcast_created
  after_update_commit :broadcast_updated, if: :saved_change_to_read_at?
  after_destroy_commit :broadcast_removed

  class << self
    def preload_for_display(notifications)
      records = notifications.to_a
      return records if records.empty?

      ActiveRecord::Associations::Preloader.new(
        records: records,
        associations: [ :project, :source, { creator: :avatar_attachment } ]
      ).call

      mentions = records.filter_map { |notification| notification.source if notification.source.is_a?(Mention) }
      if mentions.any?
        ActiveRecord::Associations::Preloader.new(
          records: mentions,
          associations: { mentionable: [ :rich_text_body, { discussable: [ :project, { recordable: :rich_text_body } ] } ] }
        ).call
      end

      messages = records.filter_map { |notification| notification.source if notification.source.is_a?(Message) }
      if messages.any?
        ActiveRecord::Associations::Preloader.new(
          records: messages,
          associations: [ :rich_text_body, { discussable: [ :project, { recordable: :rich_text_body } ] } ]
        ).call
      end

      records
    end

    def read_all(user: nil)
      now = Time.current
      update_all(read_at: now, unread_count: 0, updated_at: now)
      broadcast_badge_for(user) if user
    end

    def broadcast_badge_for(user)
      unread_count = visible_to(user).unread.count
      Turbo::StreamsChannel.broadcast_replace_to(
        user, :notifications,
        target: "incoming_badge",
        partial: "notifications/badge",
        locals: { count: unread_count }
      )
    end
  end

  def read
    update!(read_at: Time.current, unread_count: 0)
  end

  def unread
    update!(read_at: nil, unread_count: 1)
  end

  def read?
    read_at.present?
  end

  def message
    case source
    when Mention then source.mentionable
    when Message then source
    end
  end

  def record
    message&.discussable
  end

  private
    def broadcast_created
      broadcast_prepend_later_to(
        user, :notifications,
        target: "incoming_unread",
        partial: "notifications/notification",
        locals: { notification: self }
      )
      broadcast_remove_to(user, :notifications, target: "incoming-empty")
      self.class.broadcast_badge_for(user)
    end

    def broadcast_updated
      broadcast_remove_to(user, :notifications, target: self)
      target = read? ? "incoming_read" : "incoming_unread"
      broadcast_prepend_later_to(
        user, :notifications,
        target: target,
        partial: "notifications/notification",
        locals: { notification: self }
      )
      self.class.broadcast_badge_for(user)
    end

    def broadcast_removed
      broadcast_remove_to(user, :notifications, target: self)
      self.class.broadcast_badge_for(user)
    end
end
