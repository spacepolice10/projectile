json.id message.id
json.record_id message.discussable_id
json.body message.body.to_plain_text
json.body_html message.body.to_s
json.user do
  json.partial! "users/user", user: message.user
end
json.created_at message.created_at
json.updated_at message.updated_at
json.url project_record_message_url(project, record, message)
