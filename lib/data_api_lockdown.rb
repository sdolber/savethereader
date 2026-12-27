# Supabase can serve every table in the "public" schema over its Data API to
# anyone holding the project's publishable key. We don't use that API, so close
# it: row level security with no policies denies all rows, and the API's roles
# lose their grants. Rails connects as the tables' owner and is unaffected.
#
# Runs after every migration, so new tables are covered automatically.
module DataApiLockdown
  module_function

  def apply(connection = ActiveRecord::Base.connection)
    unprotected_tables(connection).each do |table|
      connection.execute "ALTER TABLE public.#{connection.quote_column_name(table)} ENABLE ROW LEVEL SECURITY"
    end

    connection.select_values("SELECT rolname FROM pg_roles WHERE rolname IN ('anon', 'authenticated')").each do |role|
      connection.execute "REVOKE ALL ON ALL TABLES IN SCHEMA public FROM #{role}"
      connection.execute "REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM #{role}"
    end
  end

  def unprotected_tables(connection = ActiveRecord::Base.connection)
    connection.select_values(<<~SQL)
      SELECT relname FROM pg_class
      WHERE relnamespace = 'public'::regnamespace AND relkind IN ('r', 'p') AND NOT relrowsecurity
      ORDER BY relname
    SQL
  end
end
