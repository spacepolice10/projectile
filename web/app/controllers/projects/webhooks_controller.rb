class Projects::WebhooksController < ApplicationController
  include ProjectScoped

  require_project_permission :allowed_create_record?
  before_action :set_webhook, only: %i[ show edit update destroy ]

  def index
    @webhooks = scoped_webhooks.includes(user: :avatar_attachment).order(created_at: :desc, id: :desc)
    @webhook = @project.webhooks.new(user: Current.user)
  end

  def show
  end

  def new
    @webhook = @project.webhooks.new(user: Current.user)
  end

  def edit
  end

  def create
    @webhook = Current.user.webhooks.new(create_webhook_params.merge(project: @project))

    if @webhook.save
      response.headers["Cache-Control"] = "no-store"
      respond_to do |format|
        format.html { render :create, status: :created }
        format.json { render :create, status: :created, location: project_webhook_url(@project, @webhook) }
      end
    else
      respond_to do |format|
        format.html do
          @webhooks = scoped_webhooks.includes(user: :avatar_attachment).order(created_at: :desc, id: :desc)
          render :index, status: :unprocessable_entity
        end
        format.json { render json: { errors: @webhook.errors.to_hash }, status: :unprocessable_entity }
      end
    end
  end

  def update
    if @webhook.update(update_webhook_params)
      notice = if @webhook.saved_change_to_active?
        @webhook.active? ? "Webhook resumed." : "Webhook paused."
      else
        "Webhook updated."
      end

      respond_to do |format|
        format.html { redirect_to project_webhooks_path(@project), notice: notice, status: :see_other }
        format.json { render :show, status: :ok }
      end
    else
      respond_to do |format|
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: { errors: @webhook.errors.to_hash }, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @webhook.destroy!
    respond_to do |format|
      format.html { redirect_to project_webhooks_path(@project), notice: "Webhook revoked.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    def scoped_webhooks
      if current_project_membership.creator?
        @project.webhooks
      else
        @project.webhooks.where(user: Current.user)
      end
    end

    def set_webhook
      @webhook = scoped_webhooks.includes(user: :avatar_attachment).find(params[:id])
    end

    def create_webhook_params
      params.expect(webhook: %i[ name ])
    end

    def update_webhook_params
      params.expect(webhook: %i[ name active ])
    end
end
