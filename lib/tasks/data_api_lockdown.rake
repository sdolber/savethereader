namespace :db do
  desc "Block Supabase's public Data API from reading our tables"
  task lock_down_data_api: :environment do
    DataApiLockdown.apply
  end
end

%w[db:prepare db:migrate db:schema:load].each do |name|
  Rake::Task[name].enhance { Rake::Task["db:lock_down_data_api"].execute }
end
