class PushSubscriptionsController < ApplicationController
  wrap_parameters :push_subscription, include: %i[ endpoint p256dh_key auth_key ]

  before_action :set_push_subscriptions

  def index
    @push_subscriptions = @push_subscriptions.order(created_at: :desc)
  end

  def create
    attributes = push_subscription_params
    @push_subscription = @push_subscriptions.find_or_initialize_by(endpoint: attributes[:endpoint])
    @push_subscription.assign_attributes(attributes.merge(user_agent: request.user_agent))

    if @push_subscription.save
      respond_to do |format|
        format.html { head :no_content }
        format.json { render :show, status: :created }
      end
    else
      respond_to do |format|
        format.html { head :unprocessable_entity }
        format.json { render json: { errors: @push_subscription.errors.to_hash }, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @push_subscriptions.find(params[:id]).destroy!

    respond_to do |format|
      format.html { redirect_back fallback_location: push_subscriptions_path, status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    def set_push_subscriptions
      @push_subscriptions = Current.user.push_subscriptions
    end

    def push_subscription_params
      params.expect(push_subscription: %i[ endpoint p256dh_key auth_key ])
    end
end
