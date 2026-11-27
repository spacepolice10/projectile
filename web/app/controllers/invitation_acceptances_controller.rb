class InvitationAcceptancesController < ApplicationController
  before_action :set_invitation

  def show
    raise ActiveRecord::RecordNotFound if @invitation.accepted? && !invited_member?
  end

  def create
    if @invitation.accepted?
      raise ActiveRecord::RecordNotFound unless invited_member?

      redirect_to @invitation.project, status: :see_other
      return
    end

    unless invited_email?
      render :show, status: :unprocessable_entity
      return
    end

    @invitation.accept!(Current.user)
    redirect_to @invitation.project, notice: "You joined #{@invitation.project.name}.", status: :see_other
  end

  private
    def set_invitation
      @invitation = ProjectInvitation.find_by!(token: params[:token])
    end

    def invited_email?
      Current.user.email_address == @invitation.email_address
    end

    def invited_member?
      invited_email? && @invitation.project.membership_of(Current.user).present?
    end
end
