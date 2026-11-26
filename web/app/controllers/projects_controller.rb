class ProjectsController < ApplicationController
  include ProjectAuthorization, AvatarUpload

  before_action :set_project, only: %i[ show edit update destroy ]
  before_action :require_project_creator, only: %i[ edit update destroy ]

  def index
    @projects = Project.where(visibility: :public).or(Project.joined_by(Current.user)).order(created_at: :desc)
    @joined_project_ids = Current.user.project_memberships.pluck(:project_id).to_set
  end

  def show
  end

  def new
    @project = Current.user.projects.new
  end

  def create
    @project = Current.user.projects.new
    if save_project
      redirect_to @project, notice: "Project created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if save_project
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
      @project = Project.where(visibility: :public).or(Project.joined_by(Current.user)).find(params[:id])
    end

    def save_project
      attributes = params.expect(project: %i[ name description avatar visibility ])
      upload = attributes.delete(:avatar)
      @project.assign_attributes(attributes)

      upload.present? ? save_avatar(@project, upload) : @project.save
    end
end
