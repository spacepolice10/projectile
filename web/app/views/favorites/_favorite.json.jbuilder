project = record.project
recordable = record.recordable
url = case record.recordable_type
when "Task" then project_task_url(project, record)
when "Note" then project_note_url(project, record)
when "Post" then project_post_url(project, record)
end

json.id record.id
json.type record.recordable_type.downcase
json.project_id project.id
json.project_name project.name
json.project_url project_url(project)
json.name recordable.name if record.note?
json.body recordable.body.to_plain_text
json.body_html recordable.body.to_s
json.completed recordable.completed if record.task?
json.user do
  json.partial! "users/user", user: record.user
end
json.favorited_at record.favorites.find { |favorite| favorite.user_id == Current.user.id }&.created_at
json.created_at record.created_at
json.updated_at record.updated_at
json.url url
json.messages_url project_record_messages_url(project, record)
