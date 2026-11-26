class Project::Permissions
  def initialize(project, user)
    @project = project
    @user = user
  end

  def membership
    return unless @project.persisted? && @user&.id
    return @membership if defined?(@membership)

    @membership = @project.project_memberships.find_by(user: @user)
  end
end
