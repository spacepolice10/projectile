json.array! @page.records do |record|
  json.partial! "projects/posts/post", project: @project, record: record
end
