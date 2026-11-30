class Projects::FavoritesController < ApplicationController
  include ProjectScoped

  before_action :require_project_member
  before_action :set_record

  def create
    @favorite = @record.favorites.find_or_create_by!(user: Current.user)
    respond_to do |format|
      format.turbo_stream
      format.html { redirect_back fallback_location: project_tasks_path(@project), status: :see_other }
      format.json { render json: { favorited: true }, status: :created }
    end
  end

  def destroy
    @record.favorites.where(user: Current.user).destroy_all
    respond_to do |format|
      format.turbo_stream
      format.html { redirect_back fallback_location: project_tasks_path(@project), status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    def set_record
      @record = @project.records.find(params[:record_id])
    end
end
