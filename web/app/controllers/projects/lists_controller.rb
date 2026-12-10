class Projects::ListsController < ApplicationController
  include ProjectScoped

  before_action :require_project_member
  require_project_permission :allowed_update_project?, except: %i[ index show ]
  before_action :set_content_type
  before_action :set_list, only: %i[ show edit update destroy ]

  def index
    @lists = lists.order(:id)
  end

  def show
    set_records
  end

  def new
    @list = lists.build
  end

  def create
    @list = lists.build(list_params)

    if @list.save
      respond_to do |format|
        format.html { redirect_to polymorphic_path(list_route), notice: "List created.", status: :see_other }
        format.json do
          @records = []
          response.set_header("Location", polymorphic_url(list_route))
          render :show, status: :created
        end
      end
    else
      render_errors(:new)
    end
  end

  def edit
  end

  def update
    if @list.update(list_params)
      respond_to do |format|
        format.html { redirect_to polymorphic_path(list_route), notice: "List updated.", status: :see_other }
        format.json do
          set_records
          render :show
        end
      end
    else
      render_errors(:edit)
    end
  end

  def destroy
    @list.remove!
    respond_to do |format|
      format.html { redirect_to polymorphic_path([ @project, @content_type.pluralize.to_sym ]), notice: "List and its #{@content_type.pluralize} deleted.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    def set_content_type
      @content_type = request.path_parameters.fetch(:content_type)
    end

    def lists
      @project.lists.where(content_type: @content_type)
    end

    def set_list
      @list = lists.find(params[:id])
    end

    def list_route
      helpers.content_list_route(@project, @content_type, @list)
    end

    def set_records
      @records = @list.item_records
        .includes(:favorites, user: :avatar_attachment, recordable: :rich_text_body)
        .order(created_at: :desc)
    end

    def list_params
      params.expect(list: :name)
    end

    def render_errors(template)
      respond_to do |format|
        format.html { render template, status: :unprocessable_entity }
        format.json { render json: { errors: @list.errors.to_hash }, status: :unprocessable_entity }
      end
    end
end
