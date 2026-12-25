class Projects::PeopleController < ApplicationController
  include ProjectScoped

  before_action :require_shareable_project
  before_action :require_project_member

  def index
    @memberships = @project.project_memberships
      .includes(user: [ :avatar_attachment, :identity ])
      .order(role: :desc, created_at: :asc, id: :asc)
    @pending_invitations_number = current_project_membership.allowed_manage_members? ? @project.project_invitations.pending.count : 0
  end
end
