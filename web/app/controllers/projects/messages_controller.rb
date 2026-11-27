class Projects::MessagesController < ApplicationController
  include ProjectAuthorization

  before_action :set_project
  before_action :require_project_member
  before_action :set_record
  before_action :require_message_create, only: :create
  before_action :set_message, only: %i[ edit update destroy ]
  before_action :require_message_update, only: %i[ edit update ]
  before_action :require_message_destroy, only: :destroy

  def index
    @message = @record.messages.build
    set_messages
  end

  def create
    @message = @record.messages.build(message_params.merge(user: Current.user))

    if @message.save
      redirect_to project_record_messages_path(@project, @record), notice: "Message sent.", status: :see_other
    else
      set_messages
      render :index, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @message.update(message_params)
      redirect_to project_record_messages_path(@project, @record), notice: "Message updated.", status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @message.destroy!
    redirect_to project_record_messages_path(@project, @record), notice: "Message deleted.", status: :see_other
  end

  private
    def set_project
      @project = Project.find(params[:project_id])
    end

    def set_record
      @record = @project.records.find(params[:record_id])
    end

    def set_message
      @message = @record.messages.find(params[:id])
    end

    def set_messages
      @messages = @record.messages.includes(:user, :rich_text_body).order(:created_at, :id)
    end

    def message_params
      params.expect(message: [ :body ])
    end
end
