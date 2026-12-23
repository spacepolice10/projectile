class Projects::TasksController < ApplicationController
  include ProjectScoped, ProjectRecordPagination, Projects::TaskWorkspace

  before_action :require_project_member
  require_project_permission :allowed_create_record?, only: %i[ new create ]
  before_action :set_record, only: %i[ show edit update destroy ]
  before_action -> { require_permission(:allowed_update_record?, @record) }, only: %i[ edit update ]
  before_action -> { require_permission(:allowed_destroy_record?, @record) }, only: :destroy

  def index
    if request.format.json?
      set_record_page @project.records.tasks
      render :index
    else
      render_task_list_view(
        scope: @project.records.open_tasks.unlisted,
        active_list: :inbox,
        heading: "Inbox",
        next_path: ->(page) { inbox_project_tasks_path(@project, page: page) },
        empty_message: "No tasks in Inbox."
      )
    end
  end

  def inbox
    render_task_list_view(
      scope: @project.records.open_tasks.unlisted,
      active_list: :inbox,
      heading: "Inbox",
      next_path: ->(page) { inbox_project_tasks_path(@project, page: page) },
      empty_message: "No tasks in Inbox."
    )
  end

  def all
    render_task_list_view(
      scope: @project.records.open_tasks,
      active_list: :all,
      heading: "All tasks",
      next_path: ->(page) { all_project_tasks_path(@project, page: page) },
      empty_message: "No open tasks."
    )
  end

  def completed
    render_task_list_view(
      scope: @project.records.completed_tasks,
      active_list: :completed,
      heading: "Completed",
      show_composer: false,
      next_path: ->(page) { completed_project_tasks_path(@project, page: page) },
      empty_message: "No completed tasks."
    )
  end

  def show
    set_lists
    @tab = params[:tab] == "discussion" ? :discussion : :details
    @messages_count = @record.messages.count
    if @tab == :discussion
      @message = @record.messages.build
      @messages = @record.messages.includes({ user: :avatar_attachment }, :rich_text_body).order(:created_at, :id)
    end
  end

  def new
    set_lists
    @task = Task.new
    @record = @project.records.new(user: Current.user, recordable: @task)
  end

  def create
    attributes = task_params.to_h.symbolize_keys
    list_id = attributes.delete(:list_id)
    @task = Task.new(attributes)
    @record = @project.records.new(user: Current.user, list_id: list_id, recordable: @task)

    if request.format.turbo_stream? && @task.body.to_plain_text.blank?
      head :unprocessable_entity
      return
    end

    if @record.save
      @record.record_activity(:created)
      respond_to do |format|
        format.turbo_stream { set_task_counts }
        format.html do
          destination = params[:composer] == "1" ? project_tasks_path(@project) : project_task_path(@project, @record)
          redirect_to destination, notice: "Task created.", status: :see_other
        end
        format.json do
          response.set_header("Location", project_task_url(@project, @record))
          render :show, status: :created
        end
      end
    else
      respond_to do |format|
        format.turbo_stream { head :unprocessable_entity }
        format.html do
          if params[:composer] == "1"
            @projects = Project.creatable_records_by(Current.user).order(:name)
            render "composer/tasks/show", status: :unprocessable_entity
          else
            set_lists
            render :new, status: :unprocessable_entity
          end
        end
        format.json { render json: { errors: @task.errors.to_hash.presence || @record.errors.to_hash }, status: :unprocessable_entity }
      end
    end
  end

  def edit
    set_lists
  end

  def update
    attributes = task_params.to_h.symbolize_keys
    @previous_list_id = @record.list_id
    saved = Record.transaction do
      if attributes.key?(:list_id)
        @record.list_id = attributes.delete(:list_id)
        raise ActiveRecord::Rollback unless @record.save
      end
      raise ActiveRecord::Rollback unless @task.update(attributes)
      if @task.saved_change_to_completed? && @task.completed? && @task.repeat.present?
        @spawned_record = @task.create_next_occurrence!
      end
      true
    end

    if saved
      record_task_update
      respond_to do |format|
        format.turbo_stream do
          set_task_counts
        end if turbo_frame_request?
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
        format.html do
          set_lists
          render :edit, status: :unprocessable_entity
        end
        format.json { render json: { errors: @task.errors.to_hash.presence || @record.errors.to_hash }, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @destroyed_list = @record.list
    @destroyed_completed = @task.completed?
    back_path = task_list_fallback_path(@record)
    @record.destroy!
    respond_to do |format|
      format.turbo_stream { set_task_counts }
      format.html { redirect_to back_path, notice: "Task deleted.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    def set_lists
      @lists = @project.lists.order(:id)
    end

    def set_record
      @record = @project.records.tasks.find(params[:id])
      @task = @record.task
    end

    def task_params
      params.expect(task: %i[ body completed deadline note list_id repeat_rule ])
    end

    def task_list_fallback_path(record)
      if record.task.completed?
        completed_project_tasks_path(@project)
      elsif record.list
        project_task_list_path(@project, record.list)
      else
        inbox_project_tasks_path(@project)
      end
    end

    def record_task_update
      if @task.saved_change_to_completed?
        @record.record_activity(@task.completed? ? :completed : :reopened)
      end

      fields = []
      fields << "body" if @task.rich_text_body&.saved_change_to_body?
      fields << "note" if @task.rich_text_note&.saved_change_to_body?
      fields << "deadline" if @task.saved_change_to_deadline?
      fields << "repeat_rule" if @task.saved_change_to_repeat_rule?
      fields << "list" if @record.saved_change_to_list_id?
      @record.record_activity(:updated, fields: fields) if fields.any?
    end
end
