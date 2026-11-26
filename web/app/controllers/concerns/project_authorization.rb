module ProjectAuthorization
  extend ActiveSupport::Concern

  included do
    helper_method :project_permissions, :project_contributor?
  end

  private
    def project_permissions
      @project_permissions ||= @project.permissions_of(Current.user)
    end

    def require_project_member
      raise ActiveRecord::RecordNotFound unless project_permissions.membership
    end

    def project_contributor?
      project_permissions.membership&.role.in?(%w[ contributor creator ])
    end

    def require_project_contributor
      raise ActiveRecord::RecordNotFound unless project_contributor?
    end

    def require_project_creator
      raise ActiveRecord::RecordNotFound unless project_permissions.membership&.creator?
    end
end
