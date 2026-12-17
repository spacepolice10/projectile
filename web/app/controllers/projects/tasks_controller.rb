class Projects::TasksController < ApplicationController
  include ProjectScoped, ProjectRecordPagination

  before_action :require_project_member
  require_project_permission :allowed_create_record?, only: %i[ new create ]
  before_action :set_record, only: %i[ show edit update destroy ]
  before_action -> { require_permission(:allowed_update_record?, @record) }, only: %i[ edit update ]
  before_action -> { require_permission(:allowed_destroy_record?, @record) }, only: :destroy

  def index
    if request.format.json? || (request.format.turbo_stream? && params[:page].present?)
      set_record_page @project.records.tasks
    else
      set_lists
      if @lists.any?
        @records = @project.records.tasks
          .includes(:favorites, user: :avatar_attachment, recordable: :rich_text_body)
          .order(created_at: :desc, id: :desc)
        @records_by_list = @records.group_by(&:list_id)
      else
        set_record_page @project.records.tasks
        @records_by_list = { nil => @page.records.to_a }
      end
    end

    respond_to do |format|
      format.turbo_stream if params[:page].present?
      format.html
      format.json
    end
  end

  def show
    set_lists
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
        format.turbo_stream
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
    set_lists unless turbo_frame_request?
  end

  def update
    attributes = task_params.to_h.symbolize_keys
    saved = Record.transaction do
      if attributes.key?(:list_id)
        @record.list_id = attributes.delete(:list_id)
        raise ActiveRecord::Rollback unless @record.save
      end
      raise ActiveRecord::Rollback unless @task.update(attributes)
      true
    end

    if saved
      record_task_update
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
        format.html do
          set_lists
          render :edit, status: :unprocessable_entity
        end
        format.json { render json: { errors: @task.errors.to_hash.presence || @record.errors.to_hash }, status: :unprocessable_entity }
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
    def set_lists
      @lists = @project.lists.task.order(:id)
    end

    def set_record
      @record = @project.records.tasks.find(params[:id])
      @task = @record.task
    end

    def task_params
      params.expect(task: %i[ body completed deadline note list_id ])
    end

    def record_task_update
      if @task.saved_change_to_completed?
        @record.record_activity(@task.completed? ? :completed : :reopened)
      end

      fields = []
      fields << "body" if @task.rich_text_body&.saved_change_to_body?
      fields << "note" if @task.rich_text_note&.saved_change_to_body?
      fields << "deadline" if @task.saved_change_to_deadline?
      fields << "list" if @record.saved_change_to_list_id?
      @record.record_activity(:updated, fields: fields) if fields.any?
    end
end
