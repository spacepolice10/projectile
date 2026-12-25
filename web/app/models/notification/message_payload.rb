class Notification::MessagePayload < Notification::DefaultPayload
  def title
    "#{creator_name} commented on #{record.search_result_name}"
  end

  def body
    excerpt(message.body.to_plain_text)
  end

  def path
    routes.project_record_messages_path(notification.project, record, anchor: ActionView::RecordIdentifier.dom_id(message))
  end

  def url
    routes.project_record_messages_url(notification.project, record, anchor: ActionView::RecordIdentifier.dom_id(message), **url_options)
  end

  private
    def message
      notification.source
    end

    def record
      message.discussable
    end
end
