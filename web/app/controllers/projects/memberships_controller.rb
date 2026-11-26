class Projects::MembershipsController < ApplicationController
  include ProjectAuthorization

  before_action :set_project
  before_action :require_project_creator
  before_action :set_membership, only: %i[ update destroy ]

  def create
    user = User.find_by(email_address: params.expect(:email_address))

    if user.nil? || user.id == @project.user_id
      redirect_to @project, alert: "Choose an existing user other than the creator.", status: :see_other
    else
      membership = @project.project_memberships.find_or_initialize_by(user: user)
      membership.update!(role: membership_role)
      redirect_to @project, notice: "Membership saved.", status: :see_other
    end
  end

  def update
    @membership.update!(role: membership_role)
    redirect_to @project, notice: "Membership updated.", status: :see_other
  end

  def destroy
    @membership.destroy!
    redirect_to @project, notice: "Member removed.", status: :see_other
  end

  private
    def set_project
      @project = Project.where(default: false).find(params[:project_id])
    end

    def set_membership
      @membership = @project.project_memberships.where.not(role: :creator).find(params[:id])
    end

    def membership_role
      role = params.fetch(:role, "follower")
      unless %w[ viewer follower contributor ].include?(role)
        raise ActionController::BadRequest, "Invalid membership role"
      end

      role
    end
end
