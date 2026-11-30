json.array! @records do |record|
  json.partial! "projects/tasks/task", project: @project, record: record
end
