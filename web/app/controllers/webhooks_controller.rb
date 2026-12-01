class WebhooksController < ApplicationController
  before_action :set_projects, only: %i[ new create ]

  def index
    @webhooks = Current.user.webhooks.includes(:project).order(created_at: :desc)
    respond_to do |format|
      format.html
      format.json { render json: @webhooks.as_json(only: %i[ id name project_id code_prefix active created_at ]) }
    end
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
        format.json { render json: { id: @webhook.id, url: webhook_intake_url(@webhook.code) }, status: :created }
      end
    else
      respond_to do |format|
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @webhook.errors, status: :unprocessable_entity }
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
      @projects = Project.created_by(Current.user).or(Project.contributed_by(Current.user)).order(:name)
    end
end
