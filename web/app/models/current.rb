class Current < ActiveSupport::CurrentAttributes
  attribute :session, :access_code

  def user
    session&.user || access_code&.user
  end
end
