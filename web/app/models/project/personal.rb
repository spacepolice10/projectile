module Project::Personal
  extend ActiveSupport::Concern
  include Avatarable

  included do
    attr_readonly :personal

    scope :personal, -> { where(personal: true) }
    scope :shareable, -> { where(personal: false) }

    before_validation :sync_personal_name, if: :personal?
    before_destroy :prevent_personal_deletion, prepend: true, if: :personal?
  end

  def deletable? = !personal?
  def shareable? = !personal?

  def name
    personal? ? (user&.name.presence || "Personal") : super
  end

  def avatar
    personal? ? user.avatar : super
  end

  def avatar_attachment
    personal? ? user.avatar_attachment : super
  end

  def avatar_version
    personal? ? user.avatar_version : super
  end

  private
    def sync_personal_name
      self.name = user&.name.presence || "Personal"
    end

    def acceptable_avatar
      super unless personal?
    end

    def prevent_personal_deletion
      return if destroyed_by_association&.active_record == User

      errors.add(:base, "Your personal project cannot be deleted.")
      throw :abort
    end
end
