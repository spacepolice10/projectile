json.array! @page.records do |record|
  json.partial! "projects/notes/note", project: @project, record: record
end
