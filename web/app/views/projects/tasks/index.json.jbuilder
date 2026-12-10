json.array! @page.records do |record|
  json.partial! "projects/tasks/task", project: @project, record: record
end
