require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "downcases and strips email_address on human identity" do
    user = User.new(identity: Human.new(email_address: " DOWNCASED@EXAMPLE.COM "))
    assert_equal("downcased@example.com", user.email_address)
  end
end
