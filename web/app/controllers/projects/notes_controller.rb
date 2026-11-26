class Projects::NotesController < ApplicationController
  include ProjectAuthorization

  before_action :set_project
  before_action :require_project_member
  before_action :require_record_create, only: %i[ new create ]
  before_action :set_record, only: %i[ show edit update destroy ]
  before_action :require_record_update, only: %i[ edit update ]
  before_action :require_record_destroy, only: :destroy

  def index
    @records = @project.records.notes.includes(recordable: :rich_text_body).order(created_at: :desc)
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
      redirect_to project_note_path(@project, @record), notice: "Note created.", status: :see_other
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @note.update(note_params)
      redirect_to project_note_path(@project, @record), notice: "Note updated.", status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @record.destroy!
    redirect_to project_notes_path(@project), notice: "Note deleted.", status: :see_other
  end

  private
    def set_project
      @project = Project.find(params[:project_id])
    end

    def set_record
      @record = @project.records.notes.find(params[:id])
      @note = @record.note
    end

    def note_params
      params.expect(note: %i[ title body ])
    end
end
