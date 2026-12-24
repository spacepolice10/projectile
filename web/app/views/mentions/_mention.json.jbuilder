message = mention.mentionable
record = message.discussable
project = mention.project

json.id mention.id
json.created_at mention.created_at
json.project do
  json.id project.id
  json.name project.name
  json.url project_url(project)
end
json.mentioner do
  json.partial! "users/user", user: mention.mentioner
end
json.message do
  json.id message.id
  json.record_id record.id
  json.record_type record.recordable_name
  json.record_name record.search_result_name
  json.body message.body.to_plain_text
  json.body_html message.body.to_s
  json.url project_record_messages_url(project, record, anchor: dom_id(message))
end
