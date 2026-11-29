require "test_helper"

class NoteTest < ActiveSupport::TestCase
  test "strips the body" do
    assert_equal "hello", Note.create!(body: "  hello ").body
  end

  test "rejects an empty or blank body" do
    assert_not Note.new(body: "").valid?
    assert_not Note.new(body: "   ").valid?
  end

  test "rejects a body over 1000 characters" do
    assert Note.new(body: "x" * 1000).valid?
    assert_not Note.new(body: "x" * 1001).valid?
  end
end
