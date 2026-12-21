class Projects::NotesController < ApplicationController
  include ProjectScoped, ProjectRecordPagination

  before_action :require_project_member
  require_project_permission :allowed_create_record?, only: %i[ new create ]
  before_action :set_record, only: %i[ show edit update destroy ]
  before_action -> { require_permission(:allowed_update_record?, @record) }, only: %i[ edit update ]
  before_action -> { require_permission(:allowed_destroy_record?, @record) }, only: :destroy

  def index
    set_record_page @project.records.notes

    respond_to do |format|
      format.turbo_stream if params[:page].present?
      format.html
      format.json
    end
  end

  def show
  end

  def new
    @note = Note.new
    @record = @project.records.new(user: Current.user, recordable: @note)
  end

  def create
    @note = Note.new(note_params)
    @record = @project.records.new(user: Current.user, recordable: @note)

    if request.format.turbo_stream? && @note.body.to_plain_text.blank?
      head :unprocessable_entity
      return
    end

    if @record.save
      @record.record_activity(:created)
      respond_to do |format|
        format.turbo_stream
        format.html do
          destination = params[:composer] == "1" ? project_notes_path(@project) : project_note_path(@project, @record)
          redirect_to destination, notice: "Note created.", status: :see_other
        end
        format.json do
          response.set_header("Location", project_note_url(@project, @record))
          render :show, status: :created
        end
      end
    else
      respond_to do |format|
        format.turbo_stream { head :unprocessable_entity }
        format.html do
          if params[:composer] == "1"
            @projects = Project.creatable_records_by(Current.user).order(:name)
            render "composer/notes/show", status: :unprocessable_entity
          else
            render :new, status: :unprocessable_entity
          end
        end
        format.json { render json: { errors: @note.errors.to_hash.presence || @record.errors.to_hash }, status: :unprocessable_entity }
      end
    end
  end

  def edit
  end

  def update
    if @note.update(note_params)
      record_note_update
      respond_to do |format|
        format.html { redirect_to project_note_path(@project, @record), notice: "Note updated.", status: :see_other }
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
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: { errors: @note.errors.to_hash.presence || @record.errors.to_hash }, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @record.destroy!
    respond_to do |format|
      format.html { redirect_to project_notes_path(@project), notice: "Note deleted.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    def set_record
      @record = @project.records.notes.find(params[:id])
      @note = @record.note
    end

    def note_params
      params.expect(note: :body)
    end

    def record_note_update
      fields = []
      fields << "body" if @note.rich_text_body&.saved_change_to_body?
      @record.record_activity(:updated, fields: fields) if fields.any?
    end
end
