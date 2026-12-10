class Projects::Tasks::SubtasksController < ApplicationController
  include ProjectScoped

  before_action :require_project_member
  before_action :set_task
  before_action -> { require_permission(:allowed_update_record?, @record) }, except: %i[ index show ]
  before_action :set_subtask, only: %i[ show edit update destroy ]

  def index
    respond_to do |format|
      format.html { redirect_to project_task_path(@project, @record, anchor: "subtasks") }
      format.json { @subtasks = @task.subtasks }
    end
  end

  def show
    respond_to do |format|
      format.html do
        redirect_to project_task_path(@project, @record, anchor: helpers.dom_id(@subtask)) unless turbo_frame_request?
      end
      format.json
    end
  end

  def new
    respond_to do |format|
      format.html { redirect_to project_task_path(@project, @record, anchor: "subtasks") }
    end
  end

  def create
    @subtask = Tasklist.create_subtask(task: @task, attributes: subtask_params)

    if @subtask.persisted?
      respond_to do |format|
        format.html { redirect_to project_task_path(@project, @record, anchor: "subtasks"), status: :see_other }
        format.turbo_stream
        format.json do
          response.set_header("Location", project_task_subtask_url(@project, @record, @subtask))
          render :show, status: :created
        end
      end
    else
      render_invalid_subtask
    end
  end

  def edit
  end

  def update
    if @subtask.update(subtask_params)
      respond_to do |format|
        format.html { redirect_to project_task_path(@project, @record, anchor: helpers.dom_id(@subtask)), status: :see_other }
        format.turbo_stream
        format.json { render :show }
      end
    else
      render_invalid_subtask
    end
  end

  def destroy
    @subtask.destroy!
    respond_to do |format|
      format.html { redirect_to project_task_path(@project, @record, anchor: "subtasks"), status: :see_other }
      format.turbo_stream
      format.json { head :no_content }
    end
  end

  private
    def set_task
      @record = @project.records.tasks.find(params[:task_id])
      @task = @record.task
    end

    def set_subtask
      @subtask = @task.subtasks.find(params[:id])
    end

    def subtask_params
      params.expect(subtask: %i[ name completed ])
    end

    def render_invalid_subtask
      respond_to do |format|
        format.html do
          render(@subtask.new_record? ? "projects/tasks/show" : :edit, status: :unprocessable_entity)
        end
        format.turbo_stream { render :invalid, status: :unprocessable_entity }
        format.json { render json: @subtask.errors, status: :unprocessable_entity }
      end
    end
end
