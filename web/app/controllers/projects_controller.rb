class ProjectsController < ApplicationController
  include ProjectAuthorization

  before_action :set_project, only: %i[ show edit update destroy ]
  require_project_permission :allowed_update_project?, only: %i[ edit update ]
  require_project_permission :allowed_destroy_project?, only: :destroy

  def index
    @projects = Project.visible_to(Current.user).order(created_at: :desc)
  end

  def show
    @members_number = @project.project_memberships.count if current_project_membership
    @memberships = @project.project_memberships.unowned.includes(:user) if current_project_membership&.allowed_manage_members?
  end

  def new
    @project = Current.user.projects.new
  end

  def create
    @project = Current.user.projects.new(project_params)
    if @project.save
      redirect_to @project, notice: "Project created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @project.update(project_params)
      redirect_to @project, notice: "Project updated.", status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    if @project.destroy
      redirect_to projects_path, notice: "Project deleted.", status: :see_other
    else
      redirect_to @project, alert: @project.errors.full_messages.to_sentence, status: :see_other
    end
  end

  private
    def set_project
      @project = Project.visible_to(Current.user).find(params[:id])
    end

    def project_params
      permitted = @project&.personal? ? %i[ description visibility ] : %i[ name description avatar visibility ]
      params.expect(project: permitted)
    end
end
