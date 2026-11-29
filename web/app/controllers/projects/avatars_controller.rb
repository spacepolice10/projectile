class Projects::AvatarsController < ApplicationController
  include ProjectScoped, AvatarServing

  before_action :require_shareable_project, only: :destroy
  require_project_permission :allowed_update_project?, only: :destroy

  def show
    serve_avatar @project, own: @project.user_id == Current.user.id
  end

  def destroy
    @project.avatar.purge_later if @project.avatar.attached?
    redirect_to @project, status: :see_other, notice: "Avatar removed."
  end
end
