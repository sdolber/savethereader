require "test_helper"

class DataApiLockdownTest < ActiveSupport::TestCase
  test "protects every table, including new ones, and Rails can still read them" do
    connection = ActiveRecord::Base.connection
    connection.create_table(:something_new) { |t| t.string :name }
    assert_includes DataApiLockdown.unprotected_tables, "something_new"

    DataApiLockdown.apply

    assert_empty DataApiLockdown.unprotected_tables
    assert_equal 2, User.count
  end
end
