module ProjectAuthorization
  extend ActiveSupport::Concern

  included do
    helper_method :current_project_membership
  end

  class_methods do
    def require_project_permission(permission, **options)
      before_action(**options) { require_permission(permission) }
    end
  end

  private
    def current_project_membership
      return @current_project_membership if defined?(@current_project_membership)

      @current_project_membership = @project.membership_of(Current.user)
    end

    def require_project_member
      render_forbidden unless current_project_membership
    end

    def require_permission(permission, *args)
      render_forbidden unless current_project_membership&.public_send(permission, *args)
    end

    def render_forbidden
      respond_to do |format|
        format.html { head :forbidden }
        format.turbo_stream { head :forbidden }
        format.json { render json: { error: "Forbidden" }, status: :forbidden }
      end
    end
end
