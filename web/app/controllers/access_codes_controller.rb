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
      respond_to do |format|
        format.html { render :create, status: :created }
        format.json { render :create, status: :created }
      end
    else
      respond_to do |format|
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @access_code.errors, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    Current.user.access_codes.find(params[:id]).destroy!
    respond_to do |format|
      format.html { redirect_to access_codes_path, status: :see_other }
      format.json { head :no_content }
    end
  end

  def current
    response.headers["Cache-Control"] = "no-store"
    if (access_code = AccessCode.authenticate(bearer_credentials))
      render json: access_code.as_json(only: %i[ id code_prefix description created_at ])
    else
      response.headers["WWW-Authenticate"] = "Bearer"
      head :unauthorized
    end
  end
end
