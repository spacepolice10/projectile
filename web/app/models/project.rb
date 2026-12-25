class Project < ApplicationRecord
  include Avatarable
  include Personal

  belongs_to :user

  has_many :records, dependent: :destroy
  has_many :activities, dependent: :delete_all
  has_many :mentions, dependent: :delete_all
  has_many :lists, dependent: :destroy
  has_many :webhooks, dependent: :destroy
  has_many :project_memberships, dependent: :destroy
  has_many :project_invitations, dependent: :destroy
  has_many :members, through: :project_memberships, source: :user

  attr_readonly :user_id
  after_create :create_creator_membership

  enum :visibility, { private: 0, public: 1 }, default: :private, prefix: true, validate: true

  validates :name, presence: true

  scope :joined_by, ->(user) do
    user&.id ? where(id: ProjectMembership.where(user: user).select(:project_id)) : none
  end

  scope :creatable_records_by, ->(user) do
    where(id: ProjectMembership.where(user: user, role: %i[ creator contributor ]).select(:project_id))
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

  def assignable_members
    members.where(project_memberships: { role: %i[ contributor creator ] })
           .includes(:avatar_attachment)
           .order(:name, :id)
  end

  def membership_of(user)
    return unless persisted? && user&.id

    project_memberships.find_by(user: user)
  end

  private
    def create_creator_membership
      project_memberships.create!(user: user, role: :creator)
    end
end
