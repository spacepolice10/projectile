json.partial! "projects/lists/list", list: @list, task_number: @open_count
json.tasks do
  json.array! (@page ? @page.records : []) do |record|
    json.partial! "projects/tasks/task", project: @project, record: record
  end
end
