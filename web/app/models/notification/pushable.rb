module Notification::Pushable
  extend ActiveSupport::Concern

  included do
    class_attribute :push_targets, default: []

    after_create_commit :push_later
  end

  class_methods do
    def register_push_target(target)
      target = resolve_push_target(target)
      push_targets << target unless push_targets.include?(target)
    end

    private
      def resolve_push_target(target)
        if target.is_a?(Symbol)
          "Notification::PushTarget::#{target.to_s.classify}".constantize
        else
          target
        end
      end
  end

  def push_later
    Notification::PushJob.perform_later(self)
  end

  def push
    return unless pushable?

    self.class.push_targets.each { |target| target.process(self) }
  end

  def payload
    "Notification::#{payload_type}Payload".constantize.new(self)
  end

  private
    def pushable?
      !read? && user_id != creator_id && project.membership_of(user).present?
    end

    def payload_type
      source_type.presence_in(%w[ Mention Message ]) || "Default"
    end
end
