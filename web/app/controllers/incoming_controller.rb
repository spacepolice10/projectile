class IncomingController < ApplicationController
  def show
    @mentions = Mention.for_user(Current.user)
      .reverse_chronologically
      .preloaded
  end
end
