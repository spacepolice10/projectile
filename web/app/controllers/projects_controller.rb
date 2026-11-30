class ProjectsController < ApplicationController
  include ProjectAuthorization

  before_action :set_project, only: %i[ show edit update destroy ]
  require_project_permission :allowed_update_project?, only: %i[ edit update ]
  require_project_permission :allowed_destroy_project?, only: :destroy

  def index
    @projects = Project.visible_to(Current.user)
      .includes(:rich_text_description, :avatar_attachment)
      .order(created_at: :desc)
    @project_roles = Current.user.project_memberships
      .where(project_id: @projects)
      .pluck(:project_id, :role)
      .to_h
  end

  def show
    if current_project_membership
      @members_number = @project.project_memberships.count
      @posts = @project.records.posts
        .includes(:favorites, user: :avatar_attachment, recordable: :rich_text_body)
        .order(created_at: :desc)
      @post_message_counts = Message.where(discussable: @posts).group(:discussable_id).count
    end
  end

  def new
    @project = Current.user.projects.new
  end

  def create
    @project = Current.user.projects.new(project_params)
    if @project.save
      @members_number = @project.project_memberships.count
      respond_to do |format|
        format.html { redirect_to @project, notice: "Project created." }
        format.json do
          response.set_header("Location", project_url(@project))
          render :show, status: :created
        end
      end
    else
      respond_to do |format|
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @project.errors, status: :unprocessable_entity }
      end
    end
  end

  def edit
  end

  def update
    if @project.update(project_params)
      @members_number = @project.project_memberships.count if current_project_membership
      respond_to do |format|
        format.html { redirect_to @project, notice: "Project updated.", status: :see_other }
        format.json { render :show }
      end
    else
      respond_to do |format|
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @project.errors, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    if @project.destroy
      respond_to do |format|
        format.html { redirect_to projects_path, notice: "Project deleted.", status: :see_other }
        format.json { head :no_content }
      end
    else
      respond_to do |format|
        format.html { redirect_to @project, alert: @project.errors.full_messages.to_sentence, status: :see_other }
        format.json { render json: @project.errors, status: :unprocessable_entity }
      end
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
