module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :resume_session
    before_action :require_authentication
    helper_method :authenticated?
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end
  end

  private
    def authenticated?
      resume_session || with_access_code?
    end

    def require_authentication
      resume_session || authenticate_by_access_code || request_authentication
    end

    def resume_session
      Current.session ||= find_session_by_cookie
    end

    def with_access_code?
      Current.access_code.present?
    end

    def find_session_by_cookie
      Session.find_by(id: cookies.signed[:session_id]) if cookies.signed[:session_id]
    end

    def authenticate_by_access_code
      return unless request.format.json?

      access_code = AccessCode.authenticate(bearer_credentials)
      return unless access_code

      Current.access_code = access_code
      true
    end

    def bearer_credentials
      request.authorization&.match(/\ABearer (\S+)\z/i)&.[](1)
    end

    def request_authentication
      respond_to do |format|
        format.html do
          session[:stashed_authentication_path] = request.fullpath if request.get? || request.head?
          redirect_to new_authentication_path
        end
        format.json do
          response.headers["WWW-Authenticate"] = "Bearer"
          render json: { error: "Unauthorized" }, status: :unauthorized
        end
      end
    end

    def stashed_authentication_path
      url_from(session.delete(:stashed_authentication_path)) || root_path
    end

    def create_session_of(user)
      user.sessions.create!(user_agent: request.user_agent, ip_address: request.remote_ip).tap do |session|
        Current.session = session
        cookies.signed.permanent[:session_id] = { value: session.id, httponly: true, same_site: :lax }
      end
    end

    def terminate_session
      Current.session.destroy
      cookies.delete(:session_id)
    end
end
