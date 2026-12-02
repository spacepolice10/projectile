module ProjectScoped
  extend ActiveSupport::Concern

  included do
    include ProjectAuthorization
    before_action :set_project
  end

  private
    def set_project
      @project = Project.visible_to(Current.user).find(request.path_parameters[:project_id] || params[:project_id])
    end

    def require_shareable_project
      raise ActiveRecord::RecordNotFound unless @project.shareable?
    end
end
