class InvitationAcceptancesController < ApplicationController
  before_action :set_invitation

  def show
    raise ActiveRecord::RecordNotFound if @invitation.accepted? && !invited_member?
  end

  def create
    if @invitation.accepted?
      raise ActiveRecord::RecordNotFound unless invited_member?

      respond_to do |format|
        format.html { redirect_to @invitation.project, status: :see_other }
        format.json { render_accepted_project }
      end
      return
    end

    unless invited_email?
      respond_to do |format|
        format.html { render :show, status: :unprocessable_entity }
        format.json { render json: { error: "This invitation is for a different email address" }, status: :unprocessable_entity }
      end
      return
    end

    @invitation.accept!(Current.user)
    respond_to do |format|
      format.html { redirect_to @invitation.project, notice: "You joined #{@invitation.project.name}.", status: :see_other }
      format.json { render_accepted_project }
    end
  end

  private
    def set_invitation
      @invitation = ProjectInvitation.find_by!(code: params[:code])
    end

    def invited_email?
      Current.user.email_address == @invitation.email_address
    end

    def invited_member?
      invited_email? && @invitation.project.membership_of(Current.user).present?
    end

    def render_accepted_project
      @project = @invitation.project
      @membership = @project.membership_of(Current.user)
      render partial: "projects/project", locals: { project: @project, role: @membership&.role }
    end
end
