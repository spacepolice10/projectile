class Projects::MembershipsController < ApplicationController
  include ProjectScoped

  before_action :require_shareable_project
  require_project_permission :allowed_manage_members?
  before_action :set_membership, only: %i[ update destroy ]

  def update
    @membership.update!(role: membership_role)
    respond_to do |format|
      format.html { redirect_to project_people_path(@project), notice: "Membership updated.", status: :see_other }
      format.json { render :show }
    end
  end

  def destroy
    @membership.destroy!
    respond_to do |format|
      format.html { redirect_to project_people_path(@project), notice: "Member removed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    def set_membership
      @membership = @project.project_memberships.unowned.find(params[:id])
    end

    def membership_role
      role = params.fetch(:role, "follower")
      unless ProjectMembership.assignable_role?(role)
        raise ActionController::BadRequest, "Invalid membership role"
      end

      role
    end
end
