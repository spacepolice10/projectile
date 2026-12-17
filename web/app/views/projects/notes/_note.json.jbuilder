note = record.note
json.id record.id
json.project_id record.project_id
json.list_id record.list_id
json.name note.name
json.body note.body.to_plain_text
json.body_html note.body.to_s
json.user do
  json.partial! "users/user", user: record.user
end
json.created_at record.created_at
json.updated_at record.updated_at
json.url project_note_url(project, record)
json.messages_url project_record_messages_url(project, record)
