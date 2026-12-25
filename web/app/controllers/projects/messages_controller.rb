class Projects::MessagesController < ApplicationController
  include ProjectScoped

  before_action :require_project_member
  before_action :set_record
  before_action -> { require_permission(:allowed_create_message?, @record) }, only: :create
  before_action :set_message, only: %i[ edit update destroy ]
  before_action -> { require_permission(:allowed_update_message?, @message) }, only: %i[ edit update ]
  before_action -> { require_permission(:allowed_destroy_message?, @message) }, only: :destroy

  def index
    @message = @record.messages.build
    set_messages

    if message_fragment_request?
      if @messages.any?
        render partial: "projects/messages/message", collection: @messages, as: :message, layout: false
      else
        head :no_content
      end
    end
  end

  def create
    @message = @record.messages.build(message_params.merge(user: Current.user))

    if @message.save
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to project_record_messages_path(@project, @record), notice: "Message sent.", status: :see_other }
        format.json { render :show, status: :created }
      end
    else
      respond_to do |format|
        format.turbo_stream { head :unprocessable_entity }
        format.html do
          set_messages
          render :index, status: :unprocessable_entity
        end
        format.json { render json: @message.errors, status: :unprocessable_entity }
      end
    end
  end

  def edit
  end

  def update
    if @message.update(message_params)
      respond_to do |format|
        format.html { redirect_to project_record_messages_path(@project, @record), notice: "Message updated.", status: :see_other }
        format.json { render :show }
      end
    else
      respond_to do |format|
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @message.errors, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @message.destroy!
    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to project_record_messages_path(@project, @record), notice: "Message deleted.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    def set_record
      @record = @project.records
        .includes(:favorites, user: :avatar_attachment, recordable: :rich_text_body)
        .find(params[:record_id])
    end

    def set_message
      @message = @record.messages.find(params[:id])
    end

    def set_messages
      scoped = @record.messages.includes({ user: [ :avatar_attachment, :identity ] }, :rich_text_body)

      @messages =
        if params[:before].present?
          scoped.page_before(@record.messages.find(params[:before]))
        elsif params[:after].present?
          scoped.page_after(@record.messages.find(params[:after]))
        else
          scoped.last_page
        end
    end

    def message_fragment_request?
      request.format.html? && (params[:before].present? || params[:after].present? || params[:fragment].present?)
    end

    def message_params
      params.expect(message: [ :body ])
    end
end
