project = notification.project
message = notification.message
record = notification.record

json.id notification.id
json.source_type notification.source_type.underscore
json.read notification.read?
json.read_at notification.read_at
json.unread_count notification.unread_count
json.created_at notification.created_at
json.title notification.payload.title
json.body notification.payload.body
json.url notification.payload.url
json.reading_url notification_reading_url(notification)

json.project do
  json.id project.id
  json.name project.name
  json.url project_url(project)
end

json.creator do
  json.partial! "users/user", user: notification.creator
end

if message && record
  json.message do
    json.id message.id
    json.record_id record.id
    json.record_type record.recordable_name
    json.record_name record.search_result_name
    json.body message.body.to_plain_text
    json.body_html message.body.to_s
    json.url project_record_messages_url(project, record, anchor: dom_id(message))
  end
end
