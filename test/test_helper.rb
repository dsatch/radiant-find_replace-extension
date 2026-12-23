# Boots Radiant, from the radiant gem, with this extension loaded, on an
# empty database in a temporary folder.
require "tmpdir"
require "fileutils"
ENV["RAILS_ENV"] = "test"
database_dir = Dir.mktmpdir("radiant_find_replace_test")
at_exit { FileUtils.remove_entry(database_dir) }
ENV["DATABASE_URL"] = "sqlite3:#{database_dir}/test.sqlite3"

radiant = Gem.loaded_specs.fetch("radiant").full_gem_path
require File.join(radiant, "config/environment")

ActiveRecord.maintain_test_schema = false
ActiveRecord::Schema.verbose = false
ActiveRecord::Migration.verbose = false
load File.join(radiant, "db/schema.rb")

require "rails/test_help"

# Radiant keeps its settings in the cache, and a file in its own tmp folder
# to say when they change. Test runs at the same time would share both, and
# read each other's settings.
Rails.cache = ActiveSupport::Cache::MemoryStore.new
Radiant::Config.define_singleton_method(:cache_path) { database_dir }
ActiveSupport::TestCase.setup { Radiant::Config.initialize_cache }

module TestPages
  # A published page with parts, such as page("About", parent: home, body: "...").
  def page(title, parent: nil, slug: title.parameterize, class_name: "Page", status: 100, published_at: 1.day.ago, **parts)
    record = class_name.constantize.new(title: title, slug: parent ? slug : "/", breadcrumb: title, parent_id: parent&.id,
                                        status_id: status, published_at: published_at)
    parts.each { |name, content| record.parts.build(name: name.to_s, content: content) }
    record.save!
    record
  end

  # What a page shows for some Radius tags.
  def render_tags(page, text)
    page = Page.find(page.id)
    page.instance_variable_set(:@request, ActionDispatch::TestRequest.create)
    page.send(:parse, text)
  end

  # Signs in to Radiant's admin. Test credentials, made here.
  def admin_sign_in(login = "admin", **roles)
    roles = { admin: true } if roles.empty?
    User.create!(name: login.capitalize, login: login, email: "#{login}@example.nz", password: "Rimu-2026",
                 password_confirmation: "Rimu-2026", **roles)
    post "/admin/login", params: { username_or_email: login, password: "Rimu-2026" }
    assert_response :redirect, "signed in to the admin"
  end
end
ActiveSupport::TestCase.include TestPages
