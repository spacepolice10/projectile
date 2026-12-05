class Projects::DashboardsController < ApplicationController
  include ProjectScoped
  include ProjectDashboard

  def show
    set_dashboard

    render "projects/show"
  end
end
