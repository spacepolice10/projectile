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
      ActiveRecord::Associations::Preloader.new(
        records: @page.records.map(&:recordable),
        associations: { assignee: :avatar_attachment }
      ).call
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
    set_movable_projects
    set_assignable_members
  end

  def new
    set_lists
    @projects = creatable_projects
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
            @projects = creatable_projects
            render "composer/tasks/show", status: :unprocessable_entity
          else
            set_lists
            @projects = creatable_projects
            render :new, status: :unprocessable_entity
          end
        end
        format.json { render json: { errors: @task.errors.to_hash.presence || @record.errors.to_hash }, status: :unprocessable_entity }
      end
    end
  end

  def edit
    set_lists
    set_movable_projects
    set_assignable_members
  end

  def update
    attributes = task_params.to_h.symbolize_keys
    @previous_list_id = @record.list_id
    target_project = resolve_target_project
    if target_project == :invalid
      respond_to do |format|
        format.turbo_stream { head :unprocessable_entity } if turbo_frame_request?
        format.html do
          set_lists
          set_movable_projects
          set_assignable_members
          render :edit, status: :unprocessable_entity
        end
        format.json { render json: { errors: @record.errors.to_hash }, status: :unprocessable_entity }
      end
      return
    end

    project_changed = target_project.present? && target_project.id != @project.id
    previous_project = @project

    saved = Record.transaction do
      if project_changed
        @record.project = target_project
        @record.list_id = nil unless attributes.key?(:list_id) && target_project.lists.exists?(attributes[:list_id])
        if @task.assignee_id.present? && !attributes.key?(:assignee_id)
          unless target_project.project_memberships.exists?(user_id: @task.assignee_id, role: %i[ contributor creator ])
            attributes[:assignee_id] = nil
          end
        end
        raise ActiveRecord::Rollback unless @record.save
        @record.activities.update_all(project_id: target_project.id)
        @project = target_project
      elsif attributes.key?(:list_id)
        @record.list_id = attributes.delete(:list_id)
        raise ActiveRecord::Rollback unless @record.save
      end
      attributes.delete(:list_id) if project_changed
      if attributes.any?
        raise ActiveRecord::Rollback unless @task.update(attributes)
        if @task.saved_change_to_completed? && @task.completed? && @task.repeat.present?
          @spawned_record = @task.create_next_occurrence!
        end
      end
      true
    end

    if saved
      record_task_update(project_changed: project_changed)
      respond_to do |format|
        format.turbo_stream do
          @message_counts = { @record.id => @record.messages.count }
          set_assignable_members
          set_task_counts
        end if turbo_frame_request? && !project_changed
        format.html do
          notice = project_changed ? "Task moved to #{@project.name}." : "Task updated."
          redirect_to project_task_path(@project, @record), notice: notice, status: :see_other
        end
        format.json do
          if request.headers["Prefer"] == "return=minimal"
            head :ok
          else
            render :show
          end
        end
      end
    else
      @project = previous_project if project_changed
      respond_to do |format|
        format.turbo_stream { head :unprocessable_entity } if turbo_frame_request?
        format.html do
          set_lists
          set_movable_projects
          set_assignable_members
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

    def creatable_projects
      Project.creatable_records_by(Current.user).includes(:avatar_attachment).order(:name).to_a
    end

    def set_movable_projects
      return unless current_project_membership&.allowed_update_record?(@record)

      @projects = creatable_projects
    end

    def set_assignable_members
      @assignable_members = @project.assignable_members.to_a
    end

    def resolve_target_project
      requested_id = (request.request_parameters["project_id"] || request.request_parameters.dig("task", "project_id") || request.query_parameters["project_id"]).presence
      return nil unless requested_id && requested_id.to_i != @project.id

      target = Project.creatable_records_by(Current.user).find_by(id: requested_id)
      return target if target

      @record.errors.add(:project_id, "is not a project you can move tasks to")
      :invalid
    end

    def set_record
      @record = @project.records.tasks.find(params[:id])
      @task = @record.task
    end

    def task_params
      params.fetch(:task, {}).permit(:body, :completed, :deadline, :note, :list_id, :repeat_rule, :assignee_id)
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

    def record_task_update(project_changed: false)
      if @task.saved_change_to_completed?
        @record.record_activity(@task.completed? ? :completed : :reopened)
      end

      fields = []
      fields << "body" if @task.rich_text_body&.saved_change_to_body?
      fields << "note" if @task.rich_text_note&.saved_change_to_body?
      fields << "deadline" if @task.saved_change_to_deadline?
      fields << "repeat_rule" if @task.saved_change_to_repeat_rule?
      fields << "assignee" if @task.saved_change_to_assignee_id?
      fields << "list" if !project_changed && @record.saved_change_to_list_id?
      fields << "project" if project_changed
      @record.record_activity(:updated, fields: fields) if fields.any?
    end
end
