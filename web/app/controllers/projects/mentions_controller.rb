class Projects::MentionsController < ApplicationController
  include ProjectScoped

  before_action :require_project_member

  def index
    @users = @project.members
      .includes(:avatar_attachment, :identity)
      .joins("LEFT JOIN humans ON users.identity_type = 'Human' AND users.identity_id = humans.id")
      .order(Arel.sql("LOWER(COALESCE(NULLIF(users.name, ''), humans.email_address, '')) ASC"), id: :asc)

    respond_to do |format|
      format.html { render layout: false }
      format.json
    end
  end
end
