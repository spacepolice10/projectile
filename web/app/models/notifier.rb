class Notifier
  attr_reader :source

  def self.for(source)
    "Notifier::#{source.class.name}Notifier".safe_constantize&.new(source)
  end

  def notify
    return [] unless should_notify?

    accessible_recipients.filter_map do |recipient|
      Notification.find_or_create_by!(
        user: recipient,
        project: project,
        creator: creator,
        source: source
      )
    rescue ActiveRecord::RecordNotUnique
      Notification.find_by(user: recipient, source: source)
    end
  end

  private
    def initialize(source)
      @source = source
    end

    def should_notify?
      creator.present? && project.present?
    end

    def accessible_recipients
      ids = Array(recipient_ids).uniq - [ creator.id ]
      return [] if ids.empty?

      project.members.where(id: ids).to_a
    end

    def creator
      raise NotImplementedError
    end

    def project
      raise NotImplementedError
    end

    def recipient_ids
      raise NotImplementedError
    end
end
