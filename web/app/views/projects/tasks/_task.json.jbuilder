task = record.task
json.id record.id
json.project_id record.project_id
json.list_id record.list_id
json.body task.body.to_plain_text
json.body_html task.body.to_s
json.completed task.completed
json.deadline task.deadline
json.repeat_rule task.repeat_rule
json.repeat_label task.repeat&.label
json.assignee_id task.assignee_id
if task.assignee
  json.assignee do
    json.partial! "users/user", user: task.assignee
  end
else
  json.assignee nil
end
json.user do
  json.partial! "users/user", user: record.user
end
json.created_at record.created_at
json.updated_at record.updated_at
json.url project_task_url(project, record)
json.messages_url project_record_messages_url(project, record)
