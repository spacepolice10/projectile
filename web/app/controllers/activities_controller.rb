class ActivitiesController < ApplicationController
  def index
    @activities = Activity.visible_to(Current.user)
      .reverse_chronologically
      .preloaded
  end
end
