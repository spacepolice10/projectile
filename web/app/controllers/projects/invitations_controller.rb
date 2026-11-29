class Projects::InvitationsController < ApplicationController
  include ProjectScoped

  before_action :require_shareable_project
  require_project_permission :allowed_manage_members?
  before_action :set_invitation, only: :destroy

  def new
    @invitation = @project.project_invitations.new
    load_pending_invitations
  end

  def create
    @invitation = @project.project_invitations.new(invitation_params)
    @invitation.inviter = Current.user

    if @invitation.save
      InvitationMailer.invite(@invitation).deliver_later
      redirect_to new_project_invitation_path(@project), notice: "Invitation sent.", status: :see_other
    else
      load_pending_invitations
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    @invitation.destroy!
    redirect_to new_project_invitation_path(@project), notice: "Invitation revoked.", status: :see_other
  end

  private
    def set_invitation
      @invitation = @project.project_invitations.pending.find(params[:id])
    end

    def load_pending_invitations
      @invitations = @project.project_invitations.pending.order(:created_at, :id)
    end

    def invitation_params
      invited = params.expect(project_invitation: %i[ email_address role ])
      unless ProjectMembership.assignable_role?(invited[:role])
        raise ActionController::BadRequest, "Invalid invitation role"
      end

      invited
    end
end
