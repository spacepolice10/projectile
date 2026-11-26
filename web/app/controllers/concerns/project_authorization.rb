module ProjectAuthorization
  extend ActiveSupport::Concern

  included do
    helper_method :project_permissions, :project_contributor_or_creator?
  end

  private
    def project_permissions
      @project_permissions ||= @project.permissions_of(Current.user)
    end

    def require_project_member
      raise ActiveRecord::RecordNotFound unless project_permissions.membership
    end

    def project_contributor_or_creator?
      membership = project_permissions.membership
      membership&.contributor? || membership&.creator?
    end

    def require_project_contributor_or_creator
      raise ActiveRecord::RecordNotFound unless project_contributor_or_creator?
    end

    def require_project_creator
      raise ActiveRecord::RecordNotFound unless project_permissions.membership&.creator?
    end
end
