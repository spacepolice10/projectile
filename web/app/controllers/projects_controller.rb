class ProjectsController < ApplicationController
  include ProjectAuthorization

  before_action :set_project, only: %i[ show edit update destroy ]
  before_action :require_project_creator, only: %i[ edit update destroy ]

  def index
    @projects = Project.order(created_at: :desc)
    @joined_project_ids = Current.user.project_memberships.pluck(:project_id).to_set
  end

  def show
  end

  def new
    @project = Current.user.projects.new
  end

  def create
    @project = Current.user.projects.new
    attributes = project_params
    upload = attributes.delete(:avatar)
    @project.assign_attributes(attributes)

    if @project.save_with_avatar(upload)
      redirect_to @project, notice: "Project created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    attributes = project_params
    upload = attributes.delete(:avatar)
    @project.assign_attributes(attributes)

    if @project.save_with_avatar(upload)
      redirect_to @project, notice: "Project updated.", status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @project.destroy!
    redirect_to projects_path, notice: "Project deleted.", status: :see_other
  end

  private
    def set_project
      @project = Project.find(params[:id])
    end

    def project_params
      params.expect(project: %i[ name description avatar visibility ])
    end
end
