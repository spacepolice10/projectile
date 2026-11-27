class Projects::FollowingsController < ApplicationController
  def create
    @project = Project.where(default: false).visible_to(Current.user).find(params[:project_id])
    @project.project_memberships.find_or_create_by!(user: Current.user)
    redirect_to @project, notice: "Following project.", status: :see_other
  end

  def destroy
    @project = Project.find(params[:project_id])
    @project.project_memberships.non_creator.find_by!(user: Current.user).destroy!
    redirect_to @project, notice: "Left project.", status: :see_other
  end
end
