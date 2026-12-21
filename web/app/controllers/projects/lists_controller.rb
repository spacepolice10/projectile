class Projects::ListsController < ApplicationController
  include ProjectScoped, ProjectRecordPagination, Projects::TaskWorkspace

  before_action :require_project_member
  require_project_permission :allowed_update_project?, except: %i[ index show ]
  before_action :set_list, only: %i[ show edit update destroy ]

  def index
    set_task_sidebar

    respond_to do |format|
      format.html do
        if turbo_frame_request?
          @active_list = resolve_active_list(params[:active])
          render :index
        else
          redirect_to project_tasks_path(@project), status: :see_other
        end
      end
      format.json
    end
  end

  def show
    if request.format.json?
      set_record_page @list.records.open_tasks
      @open_count = @list.records.open_tasks.count
      render :show
    else
      render_task_list_view(
        scope: @list.records.open_tasks,
        active_list: @list,
        heading: @list.name,
        list: @list,
        next_path: ->(page) { project_task_list_path(@project, @list, page: page) },
        empty_message: "No tasks in #{@list.name}."
      )
    end
  end

  def new
    @list = @project.lists.build
  end

  def create
    @list = @project.lists.build(list_params)

    if @list.save
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to project_task_list_path(@project, @list), notice: "List created.", status: :see_other }
        format.json do
          @page = nil
          @open_count = 0
          response.set_header("Location", project_task_list_url(@project, @list))
          render :show, status: :created
        end
      end
    else
      respond_to do |format|
        format.turbo_stream { head :unprocessable_entity }
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: { errors: @list.errors.to_hash }, status: :unprocessable_entity }
      end
    end
  end

  def edit
  end

  def update
    if @list.update(list_params)
      respond_to do |format|
        format.turbo_stream do
          @open_count = @list.records.open_tasks.count
        end
        format.html { redirect_to project_task_list_path(@project, @list), notice: "List updated.", status: :see_other }
        format.json do
          set_record_page @list.records.open_tasks
          @open_count = @list.records.open_tasks.count
          render :show
        end
      end
    else
      respond_to do |format|
        format.turbo_stream { render :edit, status: :unprocessable_entity }
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: { errors: @list.errors.to_hash }, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @list.remove!
    respond_to do |format|
      format.html { redirect_to project_tasks_path(@project), notice: "List and its tasks deleted.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    def set_list
      @list = @project.lists.find(params[:id])
    end

    def list_params
      params.expect(list: :name)
    end

    def resolve_active_list(value)
      case value.to_s
      when "inbox" then :inbox
      when "all" then :all
      when "completed" then :completed
      else @lists.find { |list| list.id.to_s == value.to_s }
      end
    end
end
