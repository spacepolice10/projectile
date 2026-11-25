require "test_helper"

class AuthCodeTest < ActiveSupport::TestCase
  test "issuing a replacement invalidates the old challenge" do
    user = users(:one)
    old_challenge, old_code = AuthCode.create_for(user)
    challenge, code = AuthCode.create_for(user)

    assert_equal 1, user.auth_codes.count
    assert_nil AuthCode.consume!(challenge: old_challenge, code: old_code)
    assert_equal user, AuthCode.consume!(challenge: challenge, code: code)
    assert_nil AuthCode.consume!(challenge: challenge, code: code)
  end

  test "a code cannot be used after expiry" do
    challenge, code = AuthCode.create_for(users(:one))
    travel AuthCode::EXPIRY + 1.second do
      assert_nil AuthCode.consume!(challenge: challenge, code: code)
    end
  end

  test "a challenge stops accepting attempts at its limit" do
    challenge, code = AuthCode.create_for(users(:one))

    AuthCode::MAX_ATTEMPTS.times do
      assert_nil AuthCode.consume!(challenge: challenge, code: "wrong")
    end
    assert_nil AuthCode.consume!(challenge: challenge, code: code)
  end
end
