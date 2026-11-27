class Project < ApplicationRecord
  include Avatarable

  belongs_to :user

  has_rich_text :description

  has_many :records, dependent: :destroy
  has_many :project_memberships, dependent: :destroy
  has_many :project_invitations, dependent: :destroy
  has_many :members, through: :project_memberships, source: :user

  attr_readonly :user_id, :default
  before_destroy :prevent_default_project_deletion, prepend: true
  after_create :create_creator_membership

  enum :visibility, { private: 0, public: 1 }, default: :private, prefix: true, validate: true

  validates :name, presence: true

  scope :joined_by, ->(user) do
    user&.id ? where(id: ProjectMembership.where(user: user).select(:project_id)) : none
  end

  scope :visible_to, ->(user) { where(visibility: :public).or(joined_by(user)) }

  scope :created_by, ->(user) do
    user&.id ? where(id: ProjectMembership.creator.where(user: user).select(:project_id)) : none
  end

  scope :contributed_by, ->(user) do
    user&.id ? where(id: ProjectMembership.contributor.where(user: user).select(:project_id)) : none
  end

  scope :followed_by, ->(user) do
    user&.id ? where(id: ProjectMembership.follower.where(user: user).select(:project_id)) : none
  end

  def membership_of(user)
    return unless persisted? && user&.id

    project_memberships.find_by(user: user)
  end

  private
    def prevent_default_project_deletion
      if default?
        errors.add(:base, "Your default project cannot be deleted.")
        throw :abort
      end
    end

    def create_creator_membership
      project_memberships.create!(user: user, role: :creator)
    end
end
