class Projects::FollowingsController < ApplicationController
  include ProjectScoped

  before_action :require_shareable_project

  def create
    @membership = @project.project_memberships.find_or_create_by!(user: Current.user)
    respond_to do |format|
      format.html { redirect_to @project, notice: "Following project.", status: :see_other }
      format.json { render "projects/memberships/show", status: :created }
    end
  end

  def destroy
    @project.project_memberships.unowned.find_by!(user: Current.user).destroy!
    respond_to do |format|
      format.html { redirect_to (@project.visibility_public? ? @project : projects_path), notice: "Left project.", status: :see_other }
      format.json { head :no_content }
    end
  end
end
