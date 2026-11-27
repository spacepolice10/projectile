class Projects::TasksController < ApplicationController
  include ProjectAuthorization

  before_action :set_project
  before_action :require_project_member
  before_action :require_record_create, only: %i[ new create ]
  before_action :set_record, only: %i[ show edit update destroy ]
  before_action :require_record_update, only: %i[ edit update ]
  before_action :require_record_destroy, only: :destroy

  def index
    @records = @project.records.tasks.includes(recordable: :rich_text_body).order(created_at: :desc)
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

    if @record.save
      redirect_to project_task_path(@project, @record), notice: "Task created.", status: :see_other
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @task.update(task_params)
      redirect_to project_task_path(@project, @record), notice: "Task updated.", status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @record.destroy!
    redirect_to project_tasks_path(@project), notice: "Task deleted.", status: :see_other
  end

  private
    def set_project
      @project = Project.find(params[:project_id])
    end

    def set_record
      @record = @project.records.tasks.find(params[:id])
      @task = @record.task
    end

    def task_params
      params.expect(task: %i[ body completed ])
    end
end
