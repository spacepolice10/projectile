module Record::ActivityTracking
  extend ActiveSupport::Concern

  included do
    has_many :activities

    after_create :track_creation
    before_destroy :track_deletion, prepend: true
  end

  def track_activity(action, creator: Current.user, **particulars)
    return unless task? || note?

    activities.create!(
      project: project,
      creator: creator,
      creator_name: creator ? (creator.name.presence || "User ##{creator.id}") : "System",
      action: "#{recordable_name}_#{action}",
      record_name: activity_record_name,
      particulars: particulars
    )
  end

  private
    def track_creation
      track_activity :created, creator: Current.user || user
    end

    def track_deletion
      track_activity :deleted unless destroyed_by_association
    end

    def activity_record_name
      recordable.body.to_plain_text.lines.map(&:strip).find(&:present?)&.truncate(160) ||
        "Untitled #{recordable_name}"
    end
end
