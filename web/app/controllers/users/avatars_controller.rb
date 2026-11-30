class Users::AvatarsController < ApplicationController
  include AvatarServing

  before_action :set_user
  before_action :require_owner, only: :destroy

  def show
    serve_avatar @user, own: @user == Current.user
  end

  def destroy
    @user.avatar.purge_later if @user.avatar.attached?
    redirect_to edit_profile_path, status: :see_other, notice: "Avatar removed."
  end

  private
    def set_user
      @user = User.find(params[:user_id])
    end

    def require_owner
      raise ActiveRecord::RecordNotFound unless @user == Current.user
    end
end
