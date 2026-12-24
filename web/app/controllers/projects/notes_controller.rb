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
    set_movable_projects
  end

  def new
    @projects = creatable_projects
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
            @projects = creatable_projects
            render "composer/notes/show", status: :unprocessable_entity
          else
            @projects = creatable_projects
            render :new, status: :unprocessable_entity
          end
        end
        format.json { render json: { errors: @note.errors.to_hash.presence || @record.errors.to_hash }, status: :unprocessable_entity }
      end
    end
  end

  def edit
    set_movable_projects
  end

  def update
    target_project = resolve_target_project
    if target_project == :invalid
      respond_to do |format|
        format.html do
          set_movable_projects
          render :edit, status: :unprocessable_entity
        end
        format.json { render json: { errors: @record.errors.to_hash }, status: :unprocessable_entity }
      end
      return
    end

    project_changed = target_project.present? && target_project.id != @project.id
    previous_project = @project
    attributes = note_params

    saved = Record.transaction do
      if project_changed
        @record.project = target_project
        raise ActiveRecord::Rollback unless @record.save
        @record.activities.update_all(project_id: target_project.id)
        @project = target_project
      end
      if attributes.present?
        raise ActiveRecord::Rollback unless @note.update(attributes)
      end
      true
    end

    if saved
      record_note_update(project_changed: project_changed)
      respond_to do |format|
        format.html do
          notice = project_changed ? "Note moved to #{@project.name}." : "Note updated."
          redirect_to project_note_path(@project, @record), notice: notice, status: :see_other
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
        format.html do
          set_movable_projects
          render :edit, status: :unprocessable_entity
        end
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
    def creatable_projects
      Project.creatable_records_by(Current.user).includes(:avatar_attachment).order(:name).to_a
    end

    def set_movable_projects
      return unless current_project_membership&.allowed_update_record?(@record)

      @projects = creatable_projects
    end

    def resolve_target_project
      requested_id = (request.request_parameters["project_id"] || request.request_parameters.dig("note", "project_id") || request.query_parameters["project_id"]).presence
      return nil unless requested_id && requested_id.to_i != @project.id

      target = Project.creatable_records_by(Current.user).find_by(id: requested_id)
      return target if target

      @record.errors.add(:project_id, "is not a project you can move notes to")
      :invalid
    end

    def set_record
      @record = @project.records.notes.find(params[:id])
      @note = @record.note
    end

    def note_params
      params.key?(:note) ? params.expect(note: :body) : {}
    end

    def record_note_update(project_changed: false)
      fields = []
      fields << "body" if @note.rich_text_body&.saved_change_to_body?
      fields << "project" if project_changed
      @record.record_activity(:updated, fields: fields) if fields.any?
    end
end
