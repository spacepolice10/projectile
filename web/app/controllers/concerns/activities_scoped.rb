module ActivitiesScoped
  extend ActiveSupport::Concern

  PAGE_SIZE = 50

  private
    def set_activities(scope)
      scope = scope.reverse_chronologically
      if (before = params[:before].to_s.to_i).positive?
        scope = scope.where(id: ...before)
      end

      @activities = scope.includes(:project).limit(PAGE_SIZE + 1).to_a
      @activities.pop if (@has_more_activities = @activities.size > PAGE_SIZE)
    end
end
