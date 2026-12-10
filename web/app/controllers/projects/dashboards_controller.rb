class Projects::DashboardsController < ApplicationController
  include ProjectScoped, ProjectRecordPagination

  def show
    if current_project_membership
      @members_number = @project.project_memberships.count
      set_post_page unless request.format.json?
    end

    render "projects/show"
  end
end
