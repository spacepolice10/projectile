require "test_helper"

class AuthCodeTest < ActiveSupport::TestCase
  test "issuing a replacement invalidates the old challenge" do
    email_address = "new@example.com"
    old_challenge, old_code = AuthCode.create_for(" NEW@example.com ")
    challenge, code = AuthCode.create_for(email_address)

    assert_equal 1, AuthCode.where(email_address: email_address).count
    assert_nil AuthCode.consume!(challenge: old_challenge, code: old_code)
    assert_equal email_address, AuthCode.consume!(challenge: challenge, code: code)
    assert_nil AuthCode.consume!(challenge: challenge, code: code)
  end

  test "a code cannot be used after expiry" do
    challenge, code = AuthCode.create_for(users(:one).email_address)
    travel AuthCode::EXPIRY + 1.second do
      assert_nil AuthCode.consume!(challenge: challenge, code: code)
    end
  end

  test "a challenge stops accepting attempts at its limit" do
    challenge, code = AuthCode.create_for(users(:one).email_address)

    AuthCode::MAX_ATTEMPTS.times do
      assert_nil AuthCode.consume!(challenge: challenge, code: "wrong")
    end
    assert_nil AuthCode.consume!(challenge: challenge, code: code)
  end
end
