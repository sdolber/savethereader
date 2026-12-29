namespace :backup do
  desc "Back up now, as happens every night"
  task create: :environment do
    abort "The storage bucket isn't set up." unless BackupBucket.configured?
    BackupJob.perform_now
    puts "Saved #{BackupBucket.key(Date.current.day)}"
  end

  desc "Restore feeds and groups from a day of the month: backup:restore[27]"
  task :restore, [ :day ] => :environment do |_, args|
    abort "Which day of the month? For example: bin/rails 'backup:restore[27]'" unless args.day.to_i.between?(1, 31)

    Backup.restore(BackupBucket.new.read(BackupBucket.key(args.day.to_i))).each do |email, result|
      puts "#{email}: #{result.to_s.humanize(capitalize: false)}"
    end
  end
end
