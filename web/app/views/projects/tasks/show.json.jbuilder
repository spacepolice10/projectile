json.partial! "projects/tasks/task", project: @project, record: @record
json.note @task.note.to_plain_text
json.note_html @task.note.to_s
json.subtasks @task.subtasks do |subtask|
  json.partial! "projects/tasks/subtasks/subtask", project: @project, record: @record, subtask: subtask
end
