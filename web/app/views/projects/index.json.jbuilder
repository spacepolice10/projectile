json.array! @projects do |project|
  json.partial! "projects/project", project: project, role: @project_roles[project.id]
end
