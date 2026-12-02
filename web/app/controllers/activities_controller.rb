class ActivitiesController < ApplicationController
  include ActivitiesScoped

  def index
    set_activities Activity.visible_to(Current.user)
  end
end
