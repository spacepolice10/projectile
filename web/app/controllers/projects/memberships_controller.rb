class Projects::MembershipsController < ApplicationController
  include ProjectAuthorization

  before_action :set_project
  before_action :require_project_update
  before_action :set_membership, only: %i[ update destroy ]

  def update
    @membership.update!(role: membership_role)
    redirect_to @project, notice: "Membership updated.", status: :see_other
  end

  def destroy
    @membership.destroy!
    redirect_to @project, notice: "Member removed.", status: :see_other
  end

  private
    def set_project
      @project = Project.where(default: false).find(params[:project_id])
    end

    def set_membership
      @membership = @project.project_memberships.non_creator.find(params[:id])
    end

    def membership_role
      role = params.fetch(:role, "follower")
      unless ProjectMembership::ASSIGNABLE_ROLES.include?(role)
        raise ActionController::BadRequest, "Invalid membership role"
      end

      role
    end
end
