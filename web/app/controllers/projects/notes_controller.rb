class Projects::NotesController < ApplicationController
  include ProjectScoped

  before_action :require_project_member
  require_project_permission :allowed_create_record?, only: %i[ new create ]
  before_action :set_record, only: %i[ show edit update destroy ]
  before_action -> { require_permission(:allowed_update_record?, @record) }, only: %i[ edit update ]
  before_action -> { require_permission(:allowed_destroy_record?, @record) }, only: :destroy

  def index
    @records = @project.records.notes
      .includes(:favorites, user: :avatar_attachment, recordable: :rich_text_body)
      .order(created_at: :desc)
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

    if @record.save
      respond_to do |format|
        format.html { redirect_to project_note_path(@project, @record), notice: "Note created.", status: :see_other }
        format.json do
          response.set_header("Location", project_note_url(@project, @record))
          render :show, status: :created
        end
      end
    else
      respond_to do |format|
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @record.errors, status: :unprocessable_entity }
      end
    end
  end

  def edit
  end

  def update
    if @note.update(note_params)
      respond_to do |format|
        format.html { redirect_to project_note_path(@project, @record), notice: "Note updated.", status: :see_other }
        format.json { render :show }
      end
    else
      respond_to do |format|
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @note.errors, status: :unprocessable_entity }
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
      params.expect(note: [ :body ])
    end
end
