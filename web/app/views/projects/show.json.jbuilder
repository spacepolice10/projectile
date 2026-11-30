json.partial! "projects/project", project: @project, role: current_project_membership&.role
json.members_count @members_number if @members_number
