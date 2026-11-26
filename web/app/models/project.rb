class Project < ApplicationRecord
  belongs_to :user

  has_rich_text :description
  has_one_attached :avatar

  has_many :records, dependent: :destroy
  has_many :project_memberships, dependent: :destroy
  has_many :members, through: :project_memberships, source: :user

  attr_readonly :user_id
  after_create :create_creator_membership

  enum :visibility, { private: 0, public: 1 }, default: :private, prefix: true, validate: true

  validates :name, presence: true
  validate :acceptable_avatar

  scope :joined_by, ->(user) do
    user&.id ? where(id: ProjectMembership.where(user: user).select(:project_id)) : none
  end

  scope :created_by, ->(user) do
    user&.id ? where(id: ProjectMembership.creator.where(user: user).select(:project_id)) : none
  end

  scope :contributed_by, ->(user) do
    user&.id ? where(id: ProjectMembership.contributor.where(user: user).select(:project_id)) : none
  end

  scope :followed_by, ->(user) do
    user&.id ? where(id: ProjectMembership.follower.where(user: user).select(:project_id)) : none
  end

  def permissions_of(user)
    Permissions.new(self, user)
  end

  private
    def create_creator_membership
      project_memberships.create!(user: user, role: :creator)
    end

    def acceptable_avatar
      return unless avatar.attached?

      unless avatar.blob.content_type.in?(%w[ image/jpeg image/png image/gif image/webp ])
        errors.add(:avatar, "must be a JPEG, PNG, GIF or WebP image")
      end

      if avatar.blob.byte_size > 5.megabytes
        errors.add(:avatar, "must be smaller than 5 MB")
      end
    end
end
