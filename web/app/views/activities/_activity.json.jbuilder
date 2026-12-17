project = activity.project
record = activity.activityable
activityable_url = if record.task?
  project_task_url(project, record)
elsif record.note?
  project_note_url(project, record)
else
  project_post_url(project, record)
end

json.id activity.id
json.action activity.action
json.particulars activity.particulars
json.description activity.description.to_plain_text
json.project_id project.id
json.project_name project.name
json.project_url project_url(project)
json.creator do
  json.partial! "users/user", user: activity.creator
end
json.activityable do
  json.id record.id
  json.type record.recordable_name
  json.url activityable_url
end
json.created_at activity.created_at
