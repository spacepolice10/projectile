class Projects::AvatarsController < ApplicationController
  include ProjectAuthorization, AvatarServing

  before_action :set_project
  before_action :require_project_creator, only: :destroy

  def show
    serve_avatar @project, own: @project.user_id == Current.user.id
  end

  def destroy
    @project.avatar.purge_later if @project.avatar.attached?
    redirect_to @project, status: :see_other, notice: "Avatar removed."
  end

  private
    def set_project
      @project = Project.visible_to(Current.user).find(params[:project_id])
    end
end
