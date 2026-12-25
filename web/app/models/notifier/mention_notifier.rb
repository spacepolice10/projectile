class Notifier::MentionNotifier < Notifier
  private
    def creator
      source.mentioner
    end

    def project
      source.project
    end

    def recipient_ids
      [ source.mentionee_id ]
    end
end
