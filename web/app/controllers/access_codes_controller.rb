class AccessCodesController < ApplicationController
  allow_unauthenticated_access only: :current

  def index
    @access_codes = Current.user.access_codes.order(created_at: :desc)
  end

  def new
    @access_code = Current.user.access_codes.new
  end

  def create
    @access_code = Current.user.access_codes.new(params.expect(access_code: [ :description ]))

    if @access_code.save
      response.headers["Cache-Control"] = "no-store"
      render :create, status: :created
    else
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    Current.user.access_codes.find(params[:id]).destroy!
    redirect_to access_codes_path, status: :see_other
  end

  def current
    response.headers["Cache-Control"] = "no-store"
    bearer = request.authorization&.match(/\ABearer (\S+)\z/i)&.[](1)
    if (access_code = AccessCode.authenticate(bearer))
      render json: access_code.as_json(only: %i[ id code_prefix description created_at ])
    else
      response.headers["WWW-Authenticate"] = "Bearer"
      head :unauthorized
    end
  end
end
