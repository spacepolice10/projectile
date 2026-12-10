json.partial! "projects/lists/list", list: @list
json.set! @content_type.pluralize do
  json.array! @records do |record|
    json.partial! "projects/#{@content_type.pluralize}/#{@content_type}", project: @project, record: record
  end
end
