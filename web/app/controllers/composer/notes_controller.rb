class Composer::NotesController < ApplicationController
  def show
    @projects = Project.creatable_records_by(Current.user).includes(:avatar_attachment).order(:name)
    @project = @projects.find_by(id: params[:project_id]) ||
      @projects.find_by(personal: true) || @projects.first
    @note = Note.new
    @record = Record.new(project: @project, user: Current.user, recordable: @note)
  end
end
