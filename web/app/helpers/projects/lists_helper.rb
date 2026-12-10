module Projects::ListsHelper
  def content_list_route(project, content_type, resource)
    [ project, content_type.to_sym, resource ]
  end
end
