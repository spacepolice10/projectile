module Activityable
  extend ActiveSupport::Concern

  included do
    has_many :activities, as: :activityable, dependent: :destroy
  end

  def record_activity(action, creator: Current.user, project: self.project, **particulars)
    return unless should_record_activity?

    activities.create!(
      project: project,
      creator: creator,
      action: "#{activityable_prefix}_#{action}",
      particulars: particulars
    )
  end

  private
    def should_record_activity?
      true
    end

    def activityable_prefix
      self.class.name.demodulize.underscore
    end
end
