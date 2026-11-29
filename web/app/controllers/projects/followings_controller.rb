class Projects::FollowingsController < ApplicationController
  include ProjectScoped

  before_action :require_shareable_project

  def create
    @project.project_memberships.find_or_create_by!(user: Current.user)
    redirect_to @project, notice: "Following project.", status: :see_other
  end

  def destroy
    @project.project_memberships.unowned.find_by!(user: Current.user).destroy!
    redirect_to (@project.visibility_public? ? @project : projects_path), notice: "Left project.", status: :see_other
  end
end
