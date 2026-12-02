module Activityable
  extend ActiveSupport::Concern

  included do
    has_many :activities, as: :activityable, dependent: :nullify
  end

  def capture_activity(action, creator: Current.user, **particulars)
    return unless should_capture_activity?

    activities.create!(
      project: project,
      creator: creator,
      creator_name: creator ? (creator.name.presence || "User ##{creator.id}") : "System",
      action: "#{activityable_prefix}_#{action}",
      activityable_name: activity_name,
      particulars: particulars
    )
  end

  private
    def should_capture_activity?
      true
    end

    def activityable_prefix
      self.class.name.demodulize.underscore
    end

    def activity_name
      name
    end
end
