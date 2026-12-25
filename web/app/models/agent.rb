class Agent < ApplicationRecord
  SCOPES = ProjectMembership::ASSIGNABLE_ROLE_LIST

  has_one :user, as: :identity, dependent: :destroy, inverse_of: :identity
  belongs_to :spawned_by, class_name: "User", optional: true

  delegate :name, :name=, to: :user, allow_nil: true

  validates :provider, length: { maximum: 120 }, allow_nil: true
  validate :validate_scopes

  def has_scope?(scope)
    Array(scopes).include?(scope.to_s)
  end

  private
    def validate_scopes
      unless scopes.is_a?(Array) && scopes.all? { |scope| scope.is_a?(String) && SCOPES.include?(scope) }
        errors.add(:scopes, "must be a list of valid scopes (#{SCOPES.join(", ")})")
      end
    end
end
