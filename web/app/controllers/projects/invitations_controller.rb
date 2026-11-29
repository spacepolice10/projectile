class Projects::InvitationsController < ApplicationController
  include ProjectAuthorization

  before_action :set_project
  before_action :require_project_update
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
    def set_project
      @project = Project.visible_to(Current.user).find(params[:project_id])
      raise ActiveRecord::RecordNotFound if @project.default?
    end

    def set_invitation
      @invitation = @project.project_invitations.pending.find(params[:id])
    end

    def load_pending_invitations
      @invitations = @project.project_invitations.pending.order(:created_at, :id)
    end

    def invitation_params
      invited = params.expect(project_invitation: %i[ email_address role ])
      unless ProjectMembership::ASSIGNABLE_ROLES.include?(invited[:role].to_s)
        raise ActionController::BadRequest, "Invalid invitation role"
      end

      invited
    end
end
