class Users::AvatarsController < ApplicationController
  include AvatarServing, AvatarUpload

  before_action :set_user
  before_action :require_owner, only: %i[ update destroy ]

  def show
    serve_avatar @user, own: @user == Current.user
  end

  def update
    if save_avatar(@user, params[:avatar])
      redirect_to profile_path, status: :see_other, notice: "Avatar updated."
    else
      render "profiles/show", status: :unprocessable_entity
    end
  end

  def destroy
    @user.avatar.purge_later if @user.avatar.attached?
    redirect_to profile_path, status: :see_other, notice: "Avatar removed."
  end

  private
    def set_user
      @user = User.find(params[:user_id])
    end

    def require_owner
      raise ActiveRecord::RecordNotFound unless @user == Current.user
    end
end
