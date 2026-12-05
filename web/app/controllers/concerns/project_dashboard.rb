module ProjectDashboard
  extend ActiveSupport::Concern

  private
    def set_dashboard
      return unless current_project_membership

      @members_number = @project.project_memberships.count
      @timeline = Project::Timeline.new(@project, before: params[:before])
    end
end
