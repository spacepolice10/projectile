class Projects::FollowingsController < ApplicationController
  before_action :set_project

  def create
    raise ActiveRecord::RecordNotFound if @project.default?
    raise ActiveRecord::RecordNotFound unless @project.visibility_public? || @project.permissions_of(Current.user).membership.present?

    @project.project_memberships.find_or_create_by!(user: Current.user)
    redirect_to @project, notice: "Following project.", status: :see_other
  end

  def destroy
    membership = @project.project_memberships.where.not(role: :creator).find_by!(user: Current.user)
    membership.destroy!
    redirect_to @project, notice: "Left project.", status: :see_other
  end

  private
    def set_project
      @project = Project.find(params[:project_id])
    end
end
