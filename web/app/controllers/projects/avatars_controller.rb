class Projects::AvatarsController < ApplicationController
  include ProjectAuthorization, AvatarServing

  before_action :set_project
  before_action :require_project_creator, only: %i[ update destroy ]

  def show
    serve_avatar @project, own: @project.user_id == Current.user.id
  end

  def update
    if params[:avatar].present? && @project.save_with_avatar(params[:avatar])
      redirect_to @project, status: :see_other, notice: "Avatar updated."
    else
      @project.errors.add(:avatar, "must be selected") if params[:avatar].blank?
      render "projects/edit", status: :unprocessable_entity
    end
  end

  def destroy
    @project.avatar.purge_later if @project.avatar.attached?
    redirect_to @project, status: :see_other, notice: "Avatar removed."
  end

  private
    def set_project
      @project = Project.find(params[:project_id])
    end
end
