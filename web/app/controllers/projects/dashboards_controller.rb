class Projects::DashboardsController < ApplicationController
  include ProjectScoped

  def show
    if current_project_membership
      @members_number = @project.project_memberships.count
      @posts = @project.records.posts
        .includes(:favorites, user: :avatar_attachment, recordable: :rich_text_body)
        .order(created_at: :desc)
      @post_message_counts = Message.where(discussable: @posts).group(:discussable_id).count
    end

    render "projects/show"
  end
end
