class Projects::InvitationsController < ApplicationController
  include ProjectScoped

  before_action :require_shareable_project
  require_project_permission :allowed_manage_members?
  before_action :set_invitation, only: :destroy

  def index
    @invitations = @project.project_invitations.pending
      .includes(inviter: :avatar_attachment)
      .order(:created_at, :id)
    @pending_invitations_number = @invitations.size
  end

  def new
    @invitation = @project.project_invitations.new
  end

  def create
    @invitation = @project.project_invitations.new(invitation_params)
    @invitation.inviter = Current.user

    if @invitation.save
      InvitationMailer.invite(@invitation).deliver_later
      respond_to do |format|
        format.html { redirect_to project_invitations_path(@project), notice: "Invitation sent.", status: :see_other }
        format.json { render :show, status: :created }
      end
    else
      respond_to do |format|
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @invitation.errors, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @invitation.destroy!
    respond_to do |format|
      format.html { redirect_to project_invitations_path(@project), notice: "Invitation revoked.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    def set_invitation
      @invitation = @project.project_invitations.pending.find(params[:id])
    end

    def invitation_params
      invited = params.expect(project_invitation: %i[ email_address role ])
      unless ProjectMembership.assignable_role?(invited[:role])
        raise ActionController::BadRequest, "Invalid invitation role"
      end

      invited
    end
end
