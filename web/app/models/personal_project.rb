class PersonalProject < Project
  before_validation :sync_name_from_user
  before_destroy :prevent_deletion, prepend: true

  def self.model_name
    Project.model_name
  end

  def personal? = true
  def deletable? = false
  def shareable? = false

  def name
    user&.name.presence || "Personal"
  end

  def avatar
    user.avatar
  end

  def avatar_attachment
    user.avatar_attachment
  end

  def avatar_version
    user.avatar_version
  end

  private
    def sync_name_from_user
      self.name = user&.name.presence || "Personal"
    end

    def acceptable_avatar
    end

    def prevent_deletion
      return if destroyed_by_association&.active_record == User

      errors.add(:base, "Your personal project cannot be deleted.")
      throw :abort
    end
end
