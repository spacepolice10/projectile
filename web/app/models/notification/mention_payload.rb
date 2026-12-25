class Notification::MentionPayload < Notification::DefaultPayload
  def title
    "#{creator_name} mentioned you"
  end

  def body
    "#{record.search_result_name}: #{excerpt(message.body.to_plain_text)}"
  end

  def path
    routes.project_record_messages_path(notification.project, record, anchor: ActionView::RecordIdentifier.dom_id(message))
  end

  def url
    routes.project_record_messages_url(notification.project, record, anchor: ActionView::RecordIdentifier.dom_id(message), **url_options)
  end

  def high_priority?
    true
  end

  private
    def message
      notification.source.mentionable
    end

    def record
      message.discussable
    end
end
