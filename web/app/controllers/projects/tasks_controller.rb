class Projects::TasksController < ApplicationController
  include ProjectScoped, ProjectRecordPagination

  before_action :require_project_member
  require_project_permission :allowed_create_record?, only: %i[ new create ]
  before_action :set_record, only: %i[ show edit update destroy ]
  before_action -> { require_permission(:allowed_update_record?, @record) }, only: %i[ edit update ]
  before_action -> { require_permission(:allowed_destroy_record?, @record) }, only: :destroy

  def index
    set_record_page @project.records.tasks
  end

  def show
  end

  def new
    @task = Task.new
    @record = @project.records.new(user: Current.user, recordable: @task)
  end

  def create
    @task = Task.new(task_params)
    @record = @project.records.new(user: Current.user, recordable: @task)

    if request.format.turbo_stream? && @task.body.to_plain_text.blank?
      head :unprocessable_entity
      return
    end

    if @record.save
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to project_task_path(@project, @record), notice: "Task created.", status: :see_other }
        format.json do
          response.set_header("Location", project_task_url(@project, @record))
          render :show, status: :created
        end
      end
    else
      respond_to do |format|
        format.turbo_stream { head :unprocessable_entity }
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @record.errors.to_hash.merge(@task.errors.to_hash), status: :unprocessable_entity }
      end
    end
  end

  def edit
  end

  def update
    if @task.update(task_params)
      respond_to do |format|
        format.turbo_stream if turbo_frame_request?
        format.html { redirect_to project_task_path(@project, @record), notice: "Task updated.", status: :see_other }
        format.json do
          if request.headers["Prefer"] == "return=minimal"
            head :ok
          else
            render :show
          end
        end
      end
    else
      respond_to do |format|
        format.turbo_stream { head :unprocessable_entity } if turbo_frame_request?
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @task.errors, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @record.destroy!
    respond_to do |format|
      format.html { redirect_to project_tasks_path(@project), notice: "Task deleted.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    def set_record
      @record = @project.records.tasks.find(params[:id])
      @task = @record.task
    end

    def task_params
      params.expect(task: %i[ body completed deadline note ])
    end
end
