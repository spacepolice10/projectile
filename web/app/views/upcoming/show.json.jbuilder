json.array! @records do |record|
  json.partial! "projects/tasks/task", project: record.project, record: record
end
