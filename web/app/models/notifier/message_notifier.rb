class Notifier::MessageNotifier < Notifier
  private
    def creator
      source.user
    end

    def project
      source.discussable&.project
    end

    def recipient_ids
      record = source.discussable
      return [] unless record.is_a?(Record)

      participant_ids = record.messages.where.not(id: source.id).distinct.pluck(:user_id)
      mentioned_ids = source.mentions.pluck(:mentionee_id)

      ([ record.user_id ] + participant_ids).uniq - mentioned_ids
    end
end
