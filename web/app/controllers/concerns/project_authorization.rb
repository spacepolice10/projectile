module ProjectAuthorization
  extend ActiveSupport::Concern

  included do
    helper_method :project_permissions
  end

  private
    def project_permissions
      @project_permissions ||= @project.permissions_of(Current.user)
    end

    def require_project_creator
      raise ActiveRecord::RecordNotFound unless project_permissions.membership&.creator?
    end
end
