class Projects::PostsController < ApplicationController
  include ProjectScoped, ProjectRecordPagination

  before_action :require_project_member
  require_project_permission :allowed_create_record?, only: :create
  before_action :set_record, only: %i[ show edit update destroy ]
  before_action -> { require_permission(:allowed_update_record?, @record) }, only: %i[ edit update ]
  before_action -> { require_permission(:allowed_destroy_record?, @record) }, only: :destroy

  def index
    set_post_page
    respond_to do |format|
      format.turbo_stream if params[:page].present?
      format.html { render "projects/show" }
      format.json
    end
  end

  def show
  end

  def create
    @post = Post.new(post_params)
    @record = @project.records.new(user: Current.user, recordable: @post)

    if request.format.turbo_stream? && @post.body.to_plain_text.blank?
      head :unprocessable_entity
      return
    end

    if @record.save
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to project_path(@project), notice: "Post published.", status: :see_other }
        format.json do
          response.set_header("Location", project_post_url(@project, @record))
          render :show, status: :created
        end
      end
    else
      respond_to do |format|
        format.turbo_stream { head :unprocessable_entity }
        format.html do
          if params[:composer] == "1"
            @projects = Project.creatable_records_by(Current.user).order(:name)
            render "composer/posts/show", status: :unprocessable_entity
          else
            redirect_to project_path(@project), alert: @record.errors.full_messages.to_sentence, status: :see_other
          end
        end
        format.json { render json: @record.errors, status: :unprocessable_entity }
      end
    end
  end

  def edit
  end

  def update
    if @post.update(post_params)
      respond_to do |format|
        format.html { redirect_to project_path(@project), notice: "Post updated.", status: :see_other }
        format.json { render :show }
      end
    else
      respond_to do |format|
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @post.errors, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @record.destroy!
    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to project_path(@project), notice: "Post deleted.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    def set_record
      @record = @project.records.posts.find(params[:id])
      @post = @record.post
    end

    def post_params
      params.expect(post: [ :body ])
    end
end
