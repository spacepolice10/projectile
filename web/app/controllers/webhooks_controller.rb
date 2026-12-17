class WebhooksController < ApplicationController
  before_action :set_projects, only: %i[ new create ]

  def index
    @webhooks = Current.user.webhooks.includes(:project).order(created_at: :desc)
    @creatable_project_ids = Project.creatable_records_by(Current.user)
      .where(id: @webhooks.map(&:project_id))
      .pluck(:id)
      .to_set
  end

  def new
    @webhook = Current.user.webhooks.new
  end

  def create
    @webhook = Current.user.webhooks.new(params.expect(webhook: %i[ name project_id ]))
    if @webhook.save
      response.headers["Cache-Control"] = "no-store"
      respond_to do |format|
        format.html { render :create, status: :created }
        format.json { render :create, status: :created }
      end
    else
      respond_to do |format|
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: { errors: @webhook.errors.to_hash }, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    Current.user.webhooks.find(params[:id]).destroy!
    respond_to do |format|
      format.html { redirect_to webhooks_path, status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    def set_projects
      @projects = Project.creatable_records_by(Current.user).order(:name)
    end
end
