class Projects::ActivitiesController < ApplicationController
  include ProjectScoped
  include ActivitiesScoped

  before_action :require_project_member

  def index
    set_activities @project.activities
  end
end
